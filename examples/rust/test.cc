#include <cstdint>

#include "gtest/gtest.h"

extern int32_t my_favorite_number();

TEST(Math, MyFavoriteNumber) {
  EXPECT_EQ(my_favorite_number(), 10);
}
