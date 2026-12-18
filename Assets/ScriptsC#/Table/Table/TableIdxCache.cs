using System.Collections.Generic;
using Table.Data;
#if !SERVER_FIGHT
using UnityEngine;
#endif

namespace UniCore
{
    public class TableIdxCache : ITableIdxCache
    {
       
        //表格索引解析器
        TableIdxParser tableIdxParser;
        //是否开启表格读取缓存
        bool bCacheRead = true;
        
        #region 表格索引数据缓存
        private Dictionary<int, TableIdArray> _cacheTableIdArray = new();
        private Dictionary<int, TableStringIdArray> _cacheTableStringIdArray = new();
        private Dictionary<int, TableComplexIdMap> _cacheTableComplexIdMap = new();
        private Dictionary<int, TableSingleIdMap> _cacheTableSingleIdMap = new(); 
        private Dictionary<int, TableCollectIdIntMap> _cacheTableCollectIdIntMap = new(); 
        private Dictionary<int, TableCollectIdIntMapNest1> _cacheTableCollectIdIntMapNest1 = new(); 
        private Dictionary<int, TableCollectIdIntMapNest2> _cacheTableCollectIdIntMapNest2 = new(); 
        private Dictionary<int, TableCollectIdStrMap> _cacheTableCollectIdStrMap = new(); 
        private Dictionary<int, TableCollectIdStrMapNest1> _cacheTableCollectIdStrMapNest1 = new(); 
        private Dictionary<int, TableCollectIdStrMapNest2> _cacheTableCollectIdStrMapNest2 = new(); 
        #endregion
        
        //模块初始化
        public void Init()
        {
            Tb.InitIdxCache(this);     //初始化，调用一次
            InitTaleIdxParse();
        }

        public void InitTaleIdxParse()
        {
            //初始化表格索引缓存
            ClearCache();
            tableIdxParser?.Dispose();
            tableIdxParser = new TableIdxParser();
            tableIdxParser.InitAsync();
        }
        
        //模块注销
        public CustomYieldInstruction Shutdown()
        {
            Dispose();
            ClearCache();
            return null;
        }

        public void ClearCache()
        {
            _cacheTableIdArray?.Clear();
            _cacheTableStringIdArray?.Clear();
            _cacheTableComplexIdMap?.Clear();
            _cacheTableSingleIdMap?.Clear();
            _cacheTableCollectIdIntMap?.Clear();
            _cacheTableCollectIdIntMapNest1?.Clear();
            _cacheTableCollectIdIntMapNest2?.Clear();
            _cacheTableCollectIdStrMap?.Clear();
            _cacheTableCollectIdStrMapNest1?.Clear();
            _cacheTableCollectIdStrMapNest2?.Clear();
        }

        public void Dispose()
        {
            //编辑器下不销毁，整个tableIdxParser一直处于静态，会持续刷新，方便使用
#if !UNITY_EDITOR
            tableIdxParser?.Dispose();
            tableIdxParser = null;
#endif
        }
        
        #region 测试接口据
        void TestLoadAllIdxData()
        {
            tableIdxParser.TestForeachIdxOffset((id, _) =>
            {
                var typeData = id / 10000;
                PBEnumIdxDataType type = (PBEnumIdxDataType)typeData;
                switch (type)
                {
                    case PBEnumIdxDataType.TableIdArray:
                        GetTableIdArray(id);
                        break;
                    case PBEnumIdxDataType.TableStringIdArray:
                        GetTableStringIdArray(id);
                        break;
                    case PBEnumIdxDataType.TableComplexIdMap:
                        GetTableComplexIdMap(id);
                        break;
                    case PBEnumIdxDataType.TableSingleIdMap:
                        GetTableSingleIdMap(id);
                        break;
                    case PBEnumIdxDataType.TableCollectIdIntMap:
                        GetTableCollectIdIntMap(id);
                        break;
                    case PBEnumIdxDataType.TableCollectIdIntMapNest1:
                        GetTableCollectIdIntMapNest1(id);
                        break;
                    case PBEnumIdxDataType.TableCollectIdIntMapNest2:
                        GetTableCollectIdIntMapNest2(id);
                        break;
                    case PBEnumIdxDataType.TableCollectIdStrMap:
                        GetTableCollectIdStrMap(id);
                        break;
                    case PBEnumIdxDataType.TableCollectIdStrMapNest1:
                        GetTableCollectIdStrMapNest1(id);
                        break;
                    case PBEnumIdxDataType.TableCollectIdStrMapNest2:
                        GetTableCollectIdStrMapNest2(id);
                        break;
                }
            });
        }
        #endregion
                
        #region 读取+缓存的接口
        public TableIdArray GetTableIdArray(int id)
        {
            if (_cacheTableIdArray == null)
                return null;
            if (_cacheTableIdArray.TryGetValue(id, out var tableIdArray))
                return tableIdArray;
            var result = tableIdxParser.ReadIdxDataAndCache(id);
            if(result != null && result is TableIdArray data)
            {                    
                _cacheTableIdArray[id] = data;
                return data;
            }
            return null;
        }
        
        public TableStringIdArray GetTableStringIdArray(int id)
        {
            if (_cacheTableStringIdArray == null)
                return null;
            if (_cacheTableStringIdArray.TryGetValue(id, out var tableStringIdArray))
                return tableStringIdArray;
            var result = tableIdxParser.ReadIdxDataAndCache(id);
            if(result != null && result is TableStringIdArray data)
            {                    
                _cacheTableStringIdArray[id] = data;
                return data;
            }
            return null;
        }
        
        public TableComplexIdMap GetTableComplexIdMap(int id)
        {
            if (_cacheTableComplexIdMap == null)
                return null;
            if (_cacheTableComplexIdMap.TryGetValue(id, out var tableComplexIdMap))
                return tableComplexIdMap;
            var result = tableIdxParser.ReadIdxDataAndCache(id);
            if(result != null && result is TableComplexIdMap data)
            {                    
                _cacheTableComplexIdMap[id] = data;
                return data;
            }
            return null;
        }
        
        public TableSingleIdMap GetTableSingleIdMap(int id)
        {
            if (_cacheTableSingleIdMap == null)
                return null;
            if (_cacheTableSingleIdMap.TryGetValue(id, out var tableSingleIdMap))
                return tableSingleIdMap;
            var result = tableIdxParser.ReadIdxDataAndCache(id);
            if(result != null && result is TableSingleIdMap data)
            {                    
                _cacheTableSingleIdMap[id] = data;
                return data;
            }
            return null;
        }
        
        public TableCollectIdIntMap GetTableCollectIdIntMap(int id)
        {
            if (_cacheTableCollectIdIntMap == null)
                return null;
            if (_cacheTableCollectIdIntMap.TryGetValue(id, out var tableCollectIdIntMap))
                return tableCollectIdIntMap;
            var result = tableIdxParser.ReadIdxDataAndCache(id);
            if(result != null && result is TableCollectIdIntMap data)
            {                    
                _cacheTableCollectIdIntMap[id] = data;
                return data;
            }
            return null;
        }
        
        public TableCollectIdIntMapNest1 GetTableCollectIdIntMapNest1(int id)
        {
            if (_cacheTableCollectIdIntMapNest1 == null)
                return null;
            if (_cacheTableCollectIdIntMapNest1.TryGetValue(id, out var tableCollectIdIntMapNest1))
                return tableCollectIdIntMapNest1;
            var result = tableIdxParser.ReadIdxDataAndCache(id);
            if(result != null && result is TableCollectIdIntMapNest1 data)
            {                    
                _cacheTableCollectIdIntMapNest1[id] = data;
                return data;
            }
            return null;
        }
        
        public TableCollectIdIntMapNest2 GetTableCollectIdIntMapNest2(int id)
        {
            if (_cacheTableCollectIdIntMapNest2 == null)
                return null;
            if (_cacheTableCollectIdIntMapNest2.TryGetValue(id, out var tableCollectIdIntMapNest2))
                return tableCollectIdIntMapNest2;
            var result = tableIdxParser.ReadIdxDataAndCache(id);
            if(result != null && result is TableCollectIdIntMapNest2 data)
            {                    
                _cacheTableCollectIdIntMapNest2[id] = data;
                return data;
            }
            return null;
        }
        
        public TableCollectIdStrMap GetTableCollectIdStrMap(int id)
        {
            if (_cacheTableCollectIdStrMap == null)
                return null;
            if (_cacheTableCollectIdStrMap.TryGetValue(id, out var tableCollectIdStrMap))
                return tableCollectIdStrMap;
            var result = tableIdxParser.ReadIdxDataAndCache(id);
            if(result != null && result is TableCollectIdStrMap data)
            {                    
                _cacheTableCollectIdStrMap[id] = data;
                return data;
            }
            return null;
        }
        
        public TableCollectIdStrMapNest1 GetTableCollectIdStrMapNest1(int id)
        {
            if (_cacheTableCollectIdStrMapNest1 == null)
                return null;
            if (_cacheTableCollectIdStrMapNest1.TryGetValue(id, out var tableCollectIdStrMapNest1))
                return tableCollectIdStrMapNest1;
            var result = tableIdxParser.ReadIdxDataAndCache(id);
            if(result != null && result is TableCollectIdStrMapNest1 data)
            {                    
                _cacheTableCollectIdStrMapNest1[id] = data;
                return data;
            }
            return null;
        }
        
        public TableCollectIdStrMapNest2 GetTableCollectIdStrMapNest2(int id)
        {
            if (_cacheTableCollectIdStrMapNest2 == null)
                return null;
            if (_cacheTableCollectIdStrMapNest2.TryGetValue(id, out var tableCollectIdStrMapNest2))
                return tableCollectIdStrMapNest2;
            var result = tableIdxParser.ReadIdxDataAndCache(id);
            if(result != null && result is TableCollectIdStrMapNest2 data)
            {                    
                _cacheTableCollectIdStrMapNest2[id] = data;
                return data;
            }
            return null;
        }
        
        #endregion
        
        public void Update(float elapsed)
        {

        }
    }
}