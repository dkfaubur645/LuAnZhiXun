package com.luan.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.luan.entity.User;
import org.apache.ibatis.annotations.Mapper;

@Mapper
public interface UserMapper extends BaseMapper<User> {}
