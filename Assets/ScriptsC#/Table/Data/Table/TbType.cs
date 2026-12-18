using System;
using System.Collections.Generic;

namespace Table.Data
{
    public partial class Tb
    {
        public static Dictionary<string, Type> TbType = new Dictionary<string, Type>()
        {
			//C战斗阵营枚举表
			{"CFightCamp", typeof(CFightCamp)},
			//专精表
			{"Specia", typeof(Specia)},
			//角色表
			{"RoleCfg", typeof(RoleCfg)},
        };

        public static Dictionary<string, IAccessor> TbAccessors = new Dictionary<string, IAccessor>()
        {
			//C战斗阵营枚举表
			{"CFightCamp", CFightCampTable},
			//专精表
			{"Specia", SpeciaTable},
			//角色表
			{"RoleCfg", RoleCfgTable},
        };
    }
}
