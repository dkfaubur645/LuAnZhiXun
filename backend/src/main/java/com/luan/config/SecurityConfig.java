package com.luan.config;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.luan.common.JwtAuthenticationFilter;
import com.luan.common.JwtUtil;
import com.luan.common.Result;
import com.luan.mapper.UserMapper;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.security.config.Customizer;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.authentication.UsernamePasswordAuthenticationFilter;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;

import java.io.IOException;
import java.util.Arrays;

/**
 * Spring Security 配置：接口级鉴权（谁能不能调这个接口）。
 *
 * <p>分层约定：
 * <ul>
 *   <li><b>本类 + {@code @PreAuthorize}</b>：接口级，声明式，替代原先散落各处的
 *       {@code if (!"admin".equals(UserContext.role())) throw new BizException(403, ...)}。</li>
 *   <li><b>Service 层</b>：行级数据隔离（{@code qw.eq("user_id", userId)} 等）必须保留，
 *       因为 Security 不知道一条记录属于谁。</li>
 * </ul>
 *
 * <p>系统角色：{@code admin}（管理员）/ {@code repairer}（处置人员），
 * 在过滤器中映射为 {@code ROLE_ADMIN} / {@code ROLE_REPAIRER}。
 */
@Configuration
@EnableWebSecurity
@EnableMethodSecurity
public class SecurityConfig {

    /** 跨域：与原 WebMvcConfigurer 的 addCorsMappings 保持一致 */
    @Bean
    public CorsConfigurationSource corsConfigurationSource() {
        CorsConfiguration cfg = new CorsConfiguration();
        cfg.setAllowedOriginPatterns(Arrays.asList("*"));
        cfg.setAllowedMethods(Arrays.asList("GET", "POST", "PUT", "DELETE", "OPTIONS"));
        cfg.setAllowedHeaders(Arrays.asList("*"));
        UrlBasedCorsConfigurationSource src = new UrlBasedCorsConfigurationSource();
        src.registerCorsConfiguration("/**", cfg);
        return src;
    }

    @Bean
    public SecurityFilterChain filterChain(HttpSecurity http, JwtUtil jwtUtil,
                                          UserMapper userMapper, ObjectMapper objectMapper)
            throws Exception {
        JwtAuthenticationFilter jwtFilter = new JwtAuthenticationFilter(jwtUtil, userMapper);

        http
                // 纯 API + JWT：无 Cookie、无表单登录，故关闭 CSRF 与默认登录方式
                .csrf(AbstractHttpConfigurer::disable)
                .cors(Customizer.withDefaults())
                .formLogin(AbstractHttpConfigurer::disable)
                .httpBasic(AbstractHttpConfigurer::disable)
                .sessionManagement(s -> s.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                .exceptionHandling(e -> e
                        .authenticationEntryPoint((req, resp, ex) ->
                                writeJson(resp, objectMapper, 401, "未登录"))
                        .accessDeniedHandler((req, resp, ex) ->
                                writeJson(resp, objectMapper, 403, "无权执行该操作")))
                .authorizeHttpRequests(a -> a
                        .requestMatchers(HttpMethod.OPTIONS, "/**").permitAll()
                        .requestMatchers("/api/auth/login", "/api/auth/register").permitAll()
                        // 摄像头设备使用独立令牌鉴权，由 Controller 校验，不使用用户 JWT
                        .requestMatchers(HttpMethod.POST, "/api/cameras/*/frames").permitAll()
                        // 证据图/巡检图要给 App 直连显示，不带 token
                        .requestMatchers("/uploads/**").permitAll()
                        .anyRequest().authenticated())
                .addFilterBefore(jwtFilter, UsernamePasswordAuthenticationFilter.class);

        return http.build();
    }

    @Bean
    public PasswordEncoder passwordEncoder() {
        return new BCryptPasswordEncoder();
    }

    /**
     * 统一输出 {@code Result} 结构。
     *
     * <p>这里刻意返回 HTTP 200：原先 AuthInterceptor 抛 BizException 由
     * GlobalExceptionHandler 兜底，返回的也是 200 + 业务码；前端按 {@code body.code} 判断成败。
     * 若此处改回 401/403 状态码，前端拦截器会走 error 分支并强制跳转登录页，
     * 与当前行为不一致，故保持兼容。
     */
    private static void writeJson(HttpServletResponse resp, ObjectMapper om, int code, String msg)
            throws IOException {
        resp.setStatus(HttpServletResponse.SC_OK);
        resp.setContentType("application/json;charset=UTF-8");
        resp.setCharacterEncoding("UTF-8");
        om.writeValue(resp.getOutputStream(), Result.fail(code, msg));
    }
}
