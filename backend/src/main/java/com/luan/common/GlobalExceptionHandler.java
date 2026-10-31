package com.luan.common;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.multipart.MaxUploadSizeExceededException;

@RestControllerAdvice
public class GlobalExceptionHandler {

    /**
     * Spring Security 的鉴权异常(@PreAuthorize 校验失败)不在此兜底：原样抛回，
     * 交由 SecurityConfig 配置的 AccessDeniedHandler 输出统一的 403 响应体。
     * 否则会被下方 Exception 兜底捕获成 500，前端看到「服务器内部错误」而非「无权执行」。
     */
    @ExceptionHandler(AccessDeniedException.class)
    public void denied(AccessDeniedException e) throws AccessDeniedException {
        throw e;
    }

    @ExceptionHandler(BizException.class)
    public Result<Void> biz(BizException e) {
        return Result.fail(e.getCode(), e.getMessage());
    }

    @ExceptionHandler(MethodArgumentNotValidException.class)
    public Result<Void> valid(MethodArgumentNotValidException e) {
        String msg = e.getBindingResult().getFieldErrors().stream()
                .findFirst().map(f -> f.getField() + ": " + f.getDefaultMessage()).orElse("参数错误");
        return Result.fail(400, msg);
    }

    @ExceptionHandler(MaxUploadSizeExceededException.class)
    public Result<Void> upload(MaxUploadSizeExceededException e) {
        return Result.fail(400, "图片不能超过10MB");
    }

    @ExceptionHandler(Exception.class)
    public Result<Void> other(Exception e) {
        log.error("unhandled", e);
        return Result.fail(500, "服务器内部错误");
    }

    private static final Logger log = LoggerFactory.getLogger(GlobalExceptionHandler.class);
}
