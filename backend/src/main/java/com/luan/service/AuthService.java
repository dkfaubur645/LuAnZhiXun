package com.luan.service;

import com.baomidou.mybatisplus.core.conditions.query.QueryWrapper;
import com.luan.common.BizException;
import com.luan.common.JwtUtil;
import com.luan.dto.LoginDTO;
import com.luan.dto.RegisterDTO;
import com.luan.entity.User;
import com.luan.mapper.UserMapper;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.stereotype.Service;

import java.time.LocalDateTime;
import java.util.HashMap;
import java.util.Map;

@Service
public class AuthService {

    private final UserMapper userMapper;
    private final JwtUtil jwtUtil;
    private final BCryptPasswordEncoder encoder = new BCryptPasswordEncoder();

    /**
     * 系统角色仅保留 管理员(admin) 与 处置人员(repairer):
     * 不支持自助注册, 处置员账号须由管理员创建。
     */
    public Map<String, Object> register(RegisterDTO dto) {
        throw new BizException(403, "系统不支持自助注册, 处置人员账号请联系管理员创建");
    }

    public Map<String, Object> login(LoginDTO dto) {
        User u = userMapper.selectOne(new QueryWrapper<User>().eq("username", dto.getUsername()));
        if (u == null || !encoder.matches(dto.getPassword(), u.getPassword()))
            throw new BizException("用户名或密码错误");
        return token(u);
    }

    private Map<String, Object> token(User u) {
        Map<String, Object> m = new HashMap<>();
        m.put("token", jwtUtil.create(u.getId(), u.getRole()));
        // Long 超出 JS 安全整数, 以字符串下发, 避免前端(尤其鸿蒙端)解析失真
        m.put("userId", String.valueOf(u.getId()));
        m.put("nickname", u.getNickname());
        m.put("role", u.getRole());
        return m;
    }

    public AuthService(UserMapper userMapper, JwtUtil jwtUtil) {
        this.userMapper = userMapper;
        this.jwtUtil = jwtUtil;
    }
}
