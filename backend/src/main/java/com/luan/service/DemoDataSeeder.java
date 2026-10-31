package com.luan.service;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import com.luan.entity.RoadIssue;
import com.luan.entity.User;
import com.luan.mapper.RoadIssueMapper;
import com.luan.mapper.UserMapper;
import com.baomidou.mybatisplus.core.conditions.query.QueryWrapper;
import org.springframework.boot.CommandLineRunner;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.stereotype.Component;

import java.time.LocalDateTime;

/** 仅初始化系统账号(登录用); 业务数据全部来自真实检测/上报, 不注入任何演示/模拟数据 */
@Component
public class DemoDataSeeder implements CommandLineRunner {

    private final UserMapper userMapper;
    private final RoadIssueMapper issueMapper;

    @Override
    public void run(String... args) {
        if (userMapper.selectCount(null) == 0) {
            BCryptPasswordEncoder enc = new BCryptPasswordEncoder();
            String pwd = enc.encode("Luan2026");
            save("admin", "管理员", "admin", pwd);
            save("repairer", "处置员小王", "repairer", pwd);
            save("repairer2", "处置员小李", "repairer", pwd);
            save("repairer3", "处置员小张", "repairer", pwd);
            log.info(">>> 演示账号已初始化: admin / repairer / repairer2 / repairer3, 密码均为 Luan2026");
        }
        // 已去模拟化: 不再注入演示问题(is_demo), 业务数据全部来自真实检测/上报
    }

    private void save(String username, String nickname, String role, String pwd) {
        User u = new User();
        u.setUsername(username); u.setPassword(pwd);
        u.setNickname(nickname); u.setRole(role);
        u.setCreateTime(LocalDateTime.now());
        userMapper.insert(u);
    }

    public DemoDataSeeder(UserMapper userMapper, RoadIssueMapper issueMapper) {
        this.userMapper = userMapper;
        this.issueMapper = issueMapper;
    }

    private static final Logger log = LoggerFactory.getLogger(DemoDataSeeder.class);
}
