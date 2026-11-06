package com.luan.config;

import org.springframework.ai.openai.OpenAiChatModel;
import org.springframework.ai.openai.OpenAiChatOptions;
import org.springframework.ai.openai.api.OpenAiApi;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnExpression;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/**
 * 仅创建视觉复核真正需要的聊天模型。
 *
 * <p>没有配置 VISION_API_KEY 时不创建该 Bean，后端继续运行，
 * AiReviewService 会按既有降级逻辑跳过视觉复核。配置 Key 后恢复完整
 * YOLO + qwen3.8-flash 双检流程。</p>
 */
@Configuration(proxyBeanMethods = false)
public class VisionModelConfig {

    @Bean
    @ConditionalOnExpression("T(org.springframework.util.StringUtils).hasText('${spring.ai.openai.api-key:}')")
    public OpenAiChatModel visionChatModel(
            @Value("${spring.ai.openai.base-url:https://dashscope.aliyuncs.com/compatible-mode}")
            String baseUrl,
            @Value("${spring.ai.openai.api-key}") String apiKey,
            @Value("${spring.ai.openai.chat.options.model:qwen3.8-flash}")
            String model,
            @Value("${spring.ai.openai.chat.options.temperature:0.2}")
            double temperature,
            @Value("${spring.ai.openai.chat.options.max-tokens:200}")
            int maxTokens) {
        OpenAiApi openAiApi = OpenAiApi.builder()
                .baseUrl(baseUrl)
                .apiKey(apiKey)
                .build();
        OpenAiChatOptions options = OpenAiChatOptions.builder()
                .model(model)
                .temperature(temperature)
                .maxTokens(maxTokens)
                .build();
        return OpenAiChatModel.builder()
                .openAiApi(openAiApi)
                .defaultOptions(options)
                .build();
    }
}
