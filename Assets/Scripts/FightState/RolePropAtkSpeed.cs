/// <summary>
/// 属性-攻击速度
/// </summary>
public class RolePropAtkSpeed : RoleProp
{
    public RolePropAtkSpeed(int baseVal, PropData propData) : base(baseVal, propData)
    {
    }

    protected override int GetBaseVal()
    {
        //受灵敏属性加成
        return propData.GetPropVal(EPropCode.Sen) * FightBalanceConfig.SenToAtkSpeed;
    }
}