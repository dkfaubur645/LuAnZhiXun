package com.luan.controller;

import com.baomidou.mybatisplus.core.conditions.query.QueryWrapper;
import com.luan.common.Result;
import com.luan.entity.User;
import com.luan.mapper.UserMapper;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.stream.Collectors;

/**
 * 用户查询接口：仅管理员可用，用于派单时选择处置人员。
 * 返回体不含密码字段。
 */
@RestController
@RequestMapping("/api/users")
public class UserController {

    private final UserMapper userMapper;

    @PreAuthorize("hasRole('ADMIN')")
    @GetMapping
    public Result<List<User>> list(@RequestParam(required = false) String role) {
        QueryWrapper<User> qw = new QueryWrapper<>();
        if (role != null && !role.isBlank()) qw.eq("role", role);
        qw.orderByAsc("id");
        List<User> list = userMapper.selectList(qw).stream().map(u -> {
            User s = new User();
            s.setId(u.getId());
            s.setUsername(u.getUsername());
            s.setNickname(u.getNickname());
            s.setRole(u.getRole());
            s.setPhone(u.getPhone());
            s.setCreateTime(u.getCreateTime());
            return s;
        }).collect(Collectors.toList());
        return Result.ok(list);
    }

    public UserController(UserMapper userMapper) {
        this.userMapper = userMapper;
    }
}
