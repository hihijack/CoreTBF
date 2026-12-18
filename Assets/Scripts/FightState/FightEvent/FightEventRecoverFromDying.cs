using System;
using System.Collections.Generic;

/// <summary>
/// 从濒死状态恢复
/// </summary>
public class FightEventRecoverFromDying : FightEventBase
{
    public Character target;
    public int currentHP;

    public FightEventRecoverFromDying(Character target, int currentHP)
    {
        this.target = target;
        this.currentHP = currentHP;
    }

    internal override FightViewCmdBase ParseToViewCmd()
    {
        return new FightViewCmdCharacterRecover(target);
    }
}
