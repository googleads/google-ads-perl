# Copyright 2026, Google LLC
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

package Google::Ads::GoogleAds::V26::Enums::LiftOutcomeEnum;

use strict;
use warnings;

use Const::Exporter enums => [
  UNSPECIFIED                       => "UNSPECIFIED",
  UNKNOWN                           => "UNKNOWN",
  POSITIVE_LIFT_DETECTED            => "POSITIVE_LIFT_DETECTED",
  AB_WINNER_WITH_LIFT               => "AB_WINNER_WITH_LIFT",
  AB_WINNER_PARITY_VS_CONTROL       => "AB_WINNER_PARITY_VS_CONTROL",
  NO_SIGNIFICANT_LIFT               => "NO_SIGNIFICANT_LIFT",
  NOT_ENOUGH_DATA                   => "NOT_ENOUGH_DATA",
  STUDY_IN_PROGRESS_WITH_LIFT       => "STUDY_IN_PROGRESS_WITH_LIFT",
  STUDY_IN_PROGRESS_NO_LIFT_YET     => "STUDY_IN_PROGRESS_NO_LIFT_YET",
  STUDY_IN_PROGRESS_COLLECTING_DATA => "STUDY_IN_PROGRESS_COLLECTING_DATA"
];

1;
