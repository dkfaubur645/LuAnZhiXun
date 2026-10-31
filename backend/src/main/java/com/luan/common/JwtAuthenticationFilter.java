package com.luan.common;

import com.luan.entity.User;
import com.luan.mapper.UserMapper;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.util.List;

/**
 * JWT 认证过滤器：由 Spring Security 在 UsernamePasswordAuthenticationFilter 之前执行，
 * 取代原先的 {@code AuthInterceptor}。
 *
 * <p>职责有二：
 * <ol>
 *   <li>填充 SecurityContext，供 {@code @PreAuthorize("hasRole('ADMIN')")} 做接口级鉴权；</li>
 *   <li>填充 UserContext，供 Service 层做行级数据隔离（谁只能看谁的数据）。</li>
 * </ol>
 *
 * <p>说明：Spring Security 只能回答「这个角色能不能进这个接口」，
 * 回答不了「这条记录属不属于你」，故行级过滤必须保留在 Service 层。
 *
 * <p>不加 {@code @Component}：否则会被 Boot 自动注册到 Servlet 容器，
 * 与 SecurityFilterChain 中的这一份重复执行。依赖由 SecurityConfig 注入。
 */
public class JwtAuthenticationFilter extends OncePerRequestFilter {

    private final JwtUtil jwtUtil;
    private final UserMapper userMapper;

    @Override
    protected void doFilterInternal(HttpServletRequest req, HttpServletResponse resp, FilterChain chain)
            throws ServletException, IOException {
        try {
            String auth = req.getHeader("Authorization");
            if (auth != null && auth.startsWith("Bearer ")) {
                // 解析失败（过期/伪造/密钥不符）由 parse 抛异常
                String[] parts = jwtUtil.parse(auth.substring(7));
                Long userId = Long.parseLong(parts[0]);
                String role = parts[1];

                // 二次校验：账号可能已被删除或改角色，以库为准
                User u = userMapper.selectById(userId);
                if (u == null || !role.equals(u.getRole())) {
                    throw new BizException(401, "登录已失效");
                }

                UserContext.set(userId, role);
                UsernamePasswordAuthenticationToken token = new UsernamePasswordAuthenticationToken(
                        userId, null, List.of(new SimpleGrantedAuthority("ROLE_" + role.toUpperCase())));
                SecurityContextHolder.getContext().setAuthentication(token);
            }
            chain.doFilter(req, resp);
        } finally {
            // 容器线程复用，必须清理，否则串号
            UserContext.clear();
            SecurityContextHolder.clearContext();
        }
    }

    public JwtAuthenticationFilter(JwtUtil jwtUtil, UserMapper userMapper) {
        this.jwtUtil = jwtUtil;
        this.userMapper = userMapper;
    }
}
