import 'package:flutter/material.dart';

const coral = Color(0xfff05a47);

class Restaurant {
  final int id;
  final String name, area, category, price, description, image;
  final double rating;

  const Restaurant(this.id, this.name, this.area, this.category, this.price,
      this.description, this.image, this.rating);
}

const restaurants = <Restaurant>[
  Restaurant(
      1,
      '온담',
      '성수',
      '한식',
      '₩₩',
      '제철 재료를 정성스럽게 담아내는 한식 다이닝',
      'https://images.unsplash.com/photo-1517248135467-4c7edcad34c4?w=900',
      4.8),
  Restaurant(2, '비아 세라', '한남', '이탈리안', '₩₩₩', '따뜻한 분위기에서 즐기는 생면 파스타',
      'https://images.unsplash.com/photo-1555396273-367ea4eb4db5?w=900', 4.7),
  Restaurant(
      3,
      '스시 하루',
      '강남',
      '일식',
      '₩₩₩₩',
      '매일 들여오는 신선한 재료로 완성하는 오마카세',
      'https://images.unsplash.com/photo-1579871494447-9811cf80d66c?w=900',
      4.9),
  Restaurant(
      4,
      '테이블 가든',
      '연남',
      '양식',
      '₩₩',
      '가까운 사람과 천천히 즐기는 계절의 맛',
      'https://images.unsplash.com/photo-1414235077428-338989a2e8c0?w=900',
      4.6),
  Restaurant(5, '화로연', '을지로', '고기', '₩₩₩', '숯불 향 가득한 특별한 저녁',
      'https://images.unsplash.com/photo-1544025162-d76694265947?w=900', 4.8),
  Restaurant(6, '모모 키친', '서촌', '아시안', '₩₩', '다채로운 향신료와 신선한 채소의 조화',
      'https://images.unsplash.com/photo-1552566626-52f8b828add9?w=900', 4.7),
];
