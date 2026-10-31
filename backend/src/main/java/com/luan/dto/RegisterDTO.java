package com.luan.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
public class RegisterDTO {
    @NotBlank @Size(min = 3, max = 30) private String username;
    @NotBlank @Size(min = 6, max = 30) private String password;
    private String nickname;
    private String phone;

    public String getUsername() {
        return username;
    }

    public void setUsername(String username) {
        this.username = username;
    }

    public String getPassword() {
        return password;
    }

    public void setPassword(String password) {
        this.password = password;
    }

    public String getNickname() {
        return nickname;
    }

    public void setNickname(String nickname) {
        this.nickname = nickname;
    }

    public String getPhone() {
        return phone;
    }

    public void setPhone(String phone) {
        this.phone = phone;
    }
}
