package com.luan.controller;

import com.luan.common.Result;
import com.luan.common.UserContext;
import com.luan.dto.LoginDTO;
import com.luan.dto.RegisterDTO;
import com.luan.entity.User;
import com.luan.mapper.UserMapper;
import com.luan.service.AuthService;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

@RestController
@RequestMapping("/api/auth")
public class AuthController {

    private final AuthService authService;
    private final UserMapper userMapper;

    @PostMapping("/register")
    public Result<Map<String, Object>> register(@Valid @RequestBody RegisterDTO dto) {
        return Result.ok(authService.register(dto));
    }

    @PostMapping("/login")
    public Result<Map<String, Object>> login(@Valid @RequestBody LoginDTO dto) {
        return Result.ok(authService.login(dto));
    }

    @GetMapping("/me")
    public Result<User> me() {
        User u = userMapper.selectById(UserContext.userId());
        if (u != null) u.setPassword(null);
        return Result.ok(u);
    }

    public AuthController(AuthService authService, UserMapper userMapper) {
        this.authService = authService;
        this.userMapper = userMapper;
    }
}
