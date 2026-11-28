# cJSON C Library API Reference

Header: `#include "cJSON.h"`

## Core Parsing & Printing
- `cJSON *cJSON_Parse(const char *value);`
- `cJSON *cJSON_ParseWithLength(const char *value, size_t buffer_length);`
- `cJSON *cJSON_ParseWithOpts(const char *value, const char **return_parse_end, cJSON_bool require_null_terminated);`
- `char *cJSON_Print(const cJSON *item);`
- `char *cJSON_PrintUnformatted(const cJSON *item);`
- `char *cJSON_PrintBuffered(const cJSON *item, int prebuffer, cJSON_bool fmt);`
- `cJSON_bool cJSON_PrintPreallocated(cJSON *item, char *buffer, const int length, const cJSON_bool format);`
- `void cJSON_Minify(char *json);`

## Creation & Manipulation
- `cJSON *cJSON_CreateObject(void);`
- `cJSON *cJSON_CreateArray(void);`
- `cJSON *cJSON_CreateString(const char *string);`
- `cJSON *cJSON_CreateNumber(double num);`
- `cJSON *cJSON_CreateBool(cJSON_bool boolean);`
- `cJSON_bool cJSON_AddItemToArray(cJSON *array, cJSON *item);`
- `cJSON_bool cJSON_AddItemToObject(cJSON *object, const char *string, cJSON *item);`
- `cJSON *cJSON_DetachItemFromArray(cJSON *array, int which);`
- `void cJSON_DeleteItemFromObject(cJSON *object, const char *string);`
- `cJSON_bool cJSON_ReplaceItemInObject(cJSON *object, const char *string, cJSON *newitem);`

## Comparison, Duplication & Cleanup
- `cJSON *cJSON_Duplicate(const cJSON *item, cJSON_bool recurse);`
- `cJSON_bool cJSON_Compare(const cJSON * const a, const cJSON * const b, const cJSON_bool case_sensitive);`
- `void cJSON_Delete(cJSON *item);`

## Rules for Valid Test Programs
- Every program must include `<stdlib.h>`, `<string.h>`, and `"cJSON.h"`.
- Every program must have `int main(void)` returning `0`.
- Always check pointers for `NULL` before dereferencing or passing to functions that require non-NULL inputs.
- Free strings returned by `cJSON_Print*` with `free()` and JSON trees with `cJSON_Delete()`.
- Exercise edge cases: deeply nested JSON, malformed buffers, `cJSON_ParseWithLength` without null terminator, mutations followed by `cJSON_Compare` and `cJSON_Duplicate`.