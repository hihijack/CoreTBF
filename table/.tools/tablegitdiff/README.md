TortoiseGit比较和合并表格比较使用的中间工具

# 安装

运行`安装.bat`
1. 增加`.jztb`类型的打开方式，关联到工具上
1. 向`TortoiseGit`注册表`DiffTools`添加`.jztb`的关联
1. 向`TortoiseGit`注册表`MergeTools`添加`.jztb`的关联
1. 向`TortoiseGit`注册表`DiffTools`添加`.xml`的关联
1. 向`TortoiseGit`注册表`MergeTools`添加`.xml`的关联

# 卸载

运行`卸载.bat`，会进行如下操作：
1. 移除`.jztb`的文件关联
1. 从`TortoiseGit`注册表`DiffTool`移除`.jztb`的关联
1. 从`TortoiseGit`注册表`MergeTool`移除`.jztb`的关联
1. 从`TortoiseGit`注册表`DiffTool`移除`.xml`的关联
1. 从`TortoiseGit`注册表`MergeTool`移除`.xml`的关联

# 使用说明
安装后，进行表格的比较或合并将自动进行冲突处理  
在比较或处理冲突时按下`Z`键打开，将不自动进行格式化  
在比较或处理冲突时按下`L`键打开，配置表将数据按每条记录折成行

# 原理

1. 打开`.jztb`时，会先从`.jztb`生成出`.xml`文件，再用`excel`打开编辑。过程中或是关闭时保存了文件，会从`.xml`生成数据回`.jztb`中
1. 比较`.jztb`时，先用这个工具进行去格式化，再启用TortoiseGit配置的相关工具进行处理
1. 比较`.xml`时，先用这个工具进行去格式化，再启用TortoiseGit配置的相关工具进行处理

# BeyondCompare使用建议

1. Diff工具的参数配置建议  
```"BeyondCompare路径"  %base %mine /title1=%bname /title2=%yname /leftreadonly```
1. Merge工具的参数配置建议  
```"BeyondCompare路径"  %mine %theirs %base %merged /title1=%yname /title2=%tname /title3=%bname /title4=%mname```