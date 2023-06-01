#include <cstdint>

#include "gtest/gtest.h"

extern "C" int32_t my_favorite_number();

TEST(Math, MyFavoriteNumber) {
  EXPECT_EQ(my_favorite_number(), 10);
}
