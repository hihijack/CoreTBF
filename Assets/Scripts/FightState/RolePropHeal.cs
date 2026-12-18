/// <summary>
/// 基础治疗量
/// </summary>
public class RolePropHeal : RoleProp
{
    public RolePropHeal(int baseVal, PropData propData) : base(baseVal, propData)
    {
    }

    protected override int GetBaseVal()
    {
        //信仰 * 5
        return propData.GetPropVal(EPropCode.Blief) * FightBalanceConfig.BliefToHeal;
    }
}