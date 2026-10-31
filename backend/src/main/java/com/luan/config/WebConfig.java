package com.luan.config;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Configuration;
import org.springframework.web.servlet.config.annotation.ResourceHandlerRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

import java.nio.file.Paths;

/**
 * Web 层配置。
 *
 * <p>鉴权与跨域已统一由 {@link SecurityConfig} 接管（原 AuthInterceptor 与
 * addCorsMappings 均移除），本类只保留静态资源映射。
 */
@Configuration
public class WebConfig implements WebMvcConfigurer {

    @Value("${luan.upload-dir}")
    private String uploadDir;

    @Override
    public void addResourceHandlers(ResourceHandlerRegistry registry) {
        registry.addResourceHandler("/uploads/**")
                .addResourceLocations(Paths.get(uploadDir).toAbsolutePath().toUri().toString());
    }
}
