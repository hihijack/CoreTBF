using System.Collections.Generic;
using System.Reflection;
using ProtoBuf;
using Table.Data;
using UniCore;
#if !SERVER_FIGHT
using UnityEngine;
#endif

namespace Project
{
    public class TableCache : ITableCache
    {
        //表格解析器
        TableParser tableParser;
        //是否开启表格读取缓存
        bool bCacheRead = true;
        //是否完成预热
        private bool warmup = false;
        //模块初始化
        public void Init()
        {
            Tb.InitCache(this);     //初始化，调用一次
            InitTableParse();
        }

        public void InitTableParse()
        {
            ClearCache();
            tableParser?.Dispose();
            tableParser = new TableParser();
            tableParser.InitAsync();
        }

        //模块注销
        public CustomYieldInstruction Shutdown()
        {
            Dispose();
            ClearCache();
            return null;
        }

        public void Dispose()
        {
            //编辑器下不销毁，整个tableParser一直处于静态，会持续刷新，方便使用
#if !UNITY_EDITOR
            //UnityEngine.Debug.LogError("tableParser Dispose");
            tableParser?.Dispose();
            tableParser = null;
#endif
        }
        
        public T ReadTableByIDAndCache<T>(string table, Dictionary<int, ITableData> cacheDict, int id) where T : class, ITableData
        {
            T record = tableParser.ReadTableRecord<T>(table, id);
            cacheDict.Add(id, record);
            return record;
        }
        
        private void CacheData(Dictionary<int, ITableData> cache, int id, ITableData data)
        {
            if(!cache.ContainsKey(id))
                cache.Add(id, data);
        }

        //预热表格，为了触发：
        //1. 表头的读取
        //2. 该表的pb内部类型反射信息的构建
        bool WarmupTable<T>(string tableName) where T : class, IExtensible
        {
            return tableParser.WarmupTable<T>(tableName);
        }
        
        //预热一批表格，主要是战斗
        //需要整成一个白名单
        public bool WarmupTable()
        {
            if (warmup) return true;
            bool warmupSuccess = true;
            warmup = true;

#if UNITY_EDITOR
            UnityEngine.Debug.Log($"战斗表格预热,warmupSuccess:{warmupSuccess}");
#endif
            
            return warmupSuccess;
        }

        /// <summary>
        /// 给战斗服用，直接预热所有表格对应的PB元数据
        /// </summary>
        /// <returns></returns>
        public bool WarmupAllTables()
        {
            bool warmupSuccess = true;
    
            foreach (var kvp in Tb.TbTypeMap)
            {
                var tableName = kvp.Key;
                var tableType = kvp.Value;
        
                // 只处理实现了 IExtensible 的类型
                if (typeof(IExtensible).IsAssignableFrom(tableType))
                {
                    MethodInfo method = typeof(TableCache).GetMethod("WarmupTable", BindingFlags.Instance | BindingFlags.NonPublic);
                    MethodInfo genericMethod = method.MakeGenericMethod(tableType);
            
                    bool result = (bool)genericMethod.Invoke(this, new object[] { tableName });
                    warmupSuccess &= result;
                }
            }
    
            return warmupSuccess;
        }

        public void Update(float elapsed)
        {

        }

        /// <summary>
        /// 从steam中读取所有表格数据并缓存
        ///     主要用于战斗服使用，如果不提前读取，运行时会有多线程访问冲突问题
        /// </summary>
        /// <returns></returns>
        public bool ReadAllAndCache()
        {
            tableParser.ReadAllTable((cache, tid, record) =>
            {
                //需要缓存在每个TbAccess内部
                CacheData(cache, tid, record);
            });
            return true;
        }

        /// <summary>
        /// 清理所有缓存
        /// </summary>
        public void ClearCache()
        {
            foreach (var KV in Tb.TbAccessors)
            {
                var tableName = KV.Key;
                var tableAccessor = KV.Value;
                tableAccessor._data.Clear();
            }
        }
    }
}


