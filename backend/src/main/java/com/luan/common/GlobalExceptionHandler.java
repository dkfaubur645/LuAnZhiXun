package com.luan.common;

import jakarta.servlet.http.HttpServletResponse;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.multipart.MaxUploadSizeExceededException;
import org.springframework.web.servlet.resource.NoResourceFoundException;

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

    /**
     * 请求不存在的图片时，Spring 已把响应标记为 image/jpeg。
     * 必须清空原响应头，否则 JSON 错误体无法写回。
     */
    @ExceptionHandler(NoResourceFoundException.class)
    public ResponseEntity<Result<Void>> notFound(NoResourceFoundException e,
                                                  HttpServletResponse response) {
        response.reset();
        return ResponseEntity.status(404)
                .contentType(MediaType.APPLICATION_JSON)
                .body(Result.fail(404, "图片或资源不存在"));
    }

    @ExceptionHandler(Exception.class)
    public ResponseEntity<Result<Void>> other(Exception e, HttpServletResponse response) {
        response.reset();
        log.error("unhandled", e);
        return ResponseEntity.status(500)
                .contentType(MediaType.APPLICATION_JSON)
                .body(Result.fail(500, "服务器内部错误"));
    }

    private static final Logger log = LoggerFactory.getLogger(GlobalExceptionHandler.class);
}
