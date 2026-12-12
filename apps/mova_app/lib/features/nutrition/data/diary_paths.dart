/// Endpoints of the diary writes that the outbox may replay.
///
/// Kept apart so both the API client and the offline overlay can name them without
/// importing each other.
const String diaryMealsPath = '/api/v1/nutrition/meals';
const String diaryWaterPath = '/api/v1/nutrition/water';
