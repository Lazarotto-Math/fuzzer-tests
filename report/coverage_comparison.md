# Comparativo de Cobertura de Código (`cJSON.c`)

| Métrica (`llvm-cov`) | Fuzz4All | LibFuzzer | Diferença (F4A - LF) |
| --- | --- | --- | --- |
| Linhas | 1053/2291 (45.96%) | 961/2291 (41.95%) | +4.02 pp |
| Regiões | 918/1642 (55.91%) | 766/1642 (46.65%) | +9.26 pp |
| Funções | 63/113 (55.75%) | 31/113 (27.43%) | +28.32 pp |
| Branches | 478/1054 (45.35%) | 469/1054 (44.50%) | +0.85 pp |

## Cobertura por Função em `cJSON.c`

- **Total de funções em `cJSON.c`**: 113
- **Cobertas por ambos**: 27
- **Exclusivas do Fuzz4All**: 36
- **Exclusivas do LibFuzzer**: 4
- **Não cobertas por nenhum**: 46

### Funções cobertas apenas pelo Fuzz4All

`cJSON.c:add_item_to_array`, `cJSON.c:add_item_to_object`, `cJSON.c:cJSON_strdup`, `cJSON.c:case_insensitive_strcmp`, `cJSON.c:get_array_item`, `cJSON.c:get_object_item`, `cJSON.c:replace_item_in_object`, `cJSON.c:suffix_object`, `cJSON_AddBoolToObject`, `cJSON_AddItemToArray`, `cJSON_AddItemToObject`, `cJSON_AddStringToObject`, `cJSON_Compare`, `cJSON_CreateBool`, `cJSON_CreateNumber`, `cJSON_CreateString`, `cJSON_DeleteItemFromObject`, `cJSON_DetachItemFromObject`, `cJSON_DetachItemViaPointer`, `cJSON_Duplicate`, `cJSON_Duplicate_rec`, `cJSON_GetArrayItem`, `cJSON_GetArraySize`, `cJSON_GetObjectItem`, `cJSON_GetObjectItemCaseSensitive`, `cJSON_IsArray`, `cJSON_IsNumber`, `cJSON_IsString`, `cJSON_Parse`, `cJSON_ParseWithLength`, `cJSON_PrintPreallocated`, `cJSON_ReplaceItemInObject`, `cJSON_ReplaceItemInObjectCaseSensitive`, `cJSON_ReplaceItemViaPointer`, `cJSON_SetNumberHelper`, `cJSON_SetValuestring`

### Funções cobertas apenas pelo LibFuzzer

`cJSON.c:parse_hex4`, `cJSON.c:skip_multiline_comment`, `cJSON.c:skip_oneline_comment`, `cJSON.c:utf16_literal_to_utf8`
