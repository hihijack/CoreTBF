using System;
using System.Collections.Generic;

namespace Table.Data
{
    public partial class Tb
    {
        static ITableCache _cache;
        public static void InitCache(ITableCache cache)
        {
            _cache = cache;
        }

		//C战斗阵营枚举表
		public class CFightCampAccessor : IAccessor
		{
			public CFightCamp this[int id]
			{
				get{
					if(!_data.TryGetValue(id, out var data)){
						data = _cache.ReadTableByIDAndCache<CFightCamp>("CFightCamp", _data, id);
					}
					return (CFightCamp)data;
				}
			}
		}
		static CFightCampAccessor _CFightCampAccessor = new CFightCampAccessor();
		public static CFightCampAccessor CFightCampTable { get{ return _CFightCampAccessor; } }

		//专精表
		public class SpeciaAccessor : IAccessor
		{
			public Specia this[int id]
			{
				get{
					if(!_data.TryGetValue(id, out var data)){
						data = _cache.ReadTableByIDAndCache<Specia>("Specia", _data, id);
					}
					return (Specia)data;
				}
			}
		}
		static SpeciaAccessor _SpeciaAccessor = new SpeciaAccessor();
		public static SpeciaAccessor SpeciaTable { get{ return _SpeciaAccessor; } }

		//角色表
		public class RoleCfgAccessor : IAccessor
		{
			public RoleCfg this[int id]
			{
				get{
					if(!_data.TryGetValue(id, out var data)){
						data = _cache.ReadTableByIDAndCache<RoleCfg>("RoleCfg", _data, id);
					}
					return (RoleCfg)data;
				}
			}
		}
		static RoleCfgAccessor _RoleCfgAccessor = new RoleCfgAccessor();
		public static RoleCfgAccessor RoleCfgTable { get{ return _RoleCfgAccessor; } }

		public static Dictionary<string, Type> TbTypeMap = new Dictionary<string, Type>()
		{
			{"CFightCamp", typeof(CFightCamp)},
			{"Specia", typeof(Specia)},
			{"RoleCfg", typeof(RoleCfg)},
		};
	}
}
