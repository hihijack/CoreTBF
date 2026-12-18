using Data;

namespace UI
{
    public class RolePropAtk : RoleProp
    {
        public RolePropAtk(int baseVal, PropData propData) : base(baseVal, propData)
        {
        }

        protected override int GetBaseVal()
        {
            //气力 * 5
            return propData.GetPropVal(EPropCode.Str) * FightBalanceConfig.StrToAtk;
        }
    }
}