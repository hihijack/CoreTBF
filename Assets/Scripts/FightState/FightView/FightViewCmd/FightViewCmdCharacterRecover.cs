using DefaultNamespace;
using System;
using System.Collections.Generic;
using UnityEngine;

/// <summary>
/// 角色从濒死状态恢复
/// </summary>
public class FightViewCmdCharacterRecover : FightViewCmdBase
{
    private Character character;

    public FightViewCmdCharacterRecover(Character character)
    {
        this.character = character;
    }

    public override void Play()
    {
        base.Play();
        Debug.Log("recover from dying: " + character.roleData.ShowName);
        character.entityCtl.SetSprite("idle");
        End();
    }
}
