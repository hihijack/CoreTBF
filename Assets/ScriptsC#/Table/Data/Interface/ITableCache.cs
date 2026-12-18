using System.Collections.Generic;

namespace Table.Data
{
    public interface ITableCache
    {
        //新的缓存方式：可减少一次字典get操作
        T ReadTableByIDAndCache<T>(string table, Dictionary<int, ITableData> cacheDict, int id) where T : class, ITableData;
    }
}
