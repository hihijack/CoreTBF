
public class RolePropAtkMagic : RoleProp
{
    public RolePropAtkMagic(int baseVal, PropData propData) : base(baseVal, propData)
    {
    }

    protected override int GetBaseVal()
    {
        //基础法术攻击 + 魔力 * 5
        return baseVal + propData.GetPropVal(EPropCode.Magic) * FightBalanceConfig.MagicToAtk;
    }
}