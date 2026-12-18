using Data;


public class RolePropHpMax : RoleProp
{
    public RolePropHpMax(int baseVal, PropData propData) : base(baseVal, propData)
    {
    }

    protected override int GetBaseVal()
    {
        //基础血量 + 体质 * 10
        return baseVal + propData.GetPropVal(EPropCode.Physique) * FightBalanceConfig.PyhsiqueToHPCoef;
    }
}