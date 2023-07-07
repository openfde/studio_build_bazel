# Copyright (C) 2023 The Android Open Source Project
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
import unittest
from pathlib import Path

from plot_metrics import prepare_script


class PlotMetricsTest(unittest.TestCase):

  def test_prepare_script(self):
    csv_data = (
      'cuj,targets,SOONG_ONLY,MIXED_PROD,MIXED_STAGING\n'
      'c1,libc adbd,5:01,7:23,9:01')
    script = prepare_script(csv_data, Path('blah'))
    with self.subTest('inlines csv data'):
      self.assertTrue(f'$data << EOD\n{csv_data}\nEOD' in script)
    with self.subTest('has 3 lines for 3 build types'):
      self.assertTrue(r'plot for[i=3:5] $data using' in script)


if __name__ == '__main__':
  unittest.main()
