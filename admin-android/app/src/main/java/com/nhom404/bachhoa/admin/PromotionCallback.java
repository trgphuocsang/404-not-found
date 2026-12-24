package com.nhom404.bachhoa.admin;

public interface PromotionCallback<T> {
    void onSuccess(T data);
    void onError(String message);
}