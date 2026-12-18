namespace Table.Data
{
    public interface ITableIdxCache
    {
        public TableIdArray GetTableIdArray(int id);
        public TableStringIdArray GetTableStringIdArray(int id);
        public TableComplexIdMap GetTableComplexIdMap(int id);
        public TableSingleIdMap GetTableSingleIdMap(int id);
        public TableCollectIdIntMap GetTableCollectIdIntMap(int id);
        public TableCollectIdIntMapNest1 GetTableCollectIdIntMapNest1(int id);
        public TableCollectIdIntMapNest2 GetTableCollectIdIntMapNest2(int id);
        public TableCollectIdStrMap GetTableCollectIdStrMap(int id);
        public TableCollectIdStrMapNest1 GetTableCollectIdStrMapNest1(int id);
        public TableCollectIdStrMapNest2 GetTableCollectIdStrMapNest2(int id);
    }
}
