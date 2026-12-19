# scripts/powershell.ps1 が使う PSScriptAnalyzer の設定
@{
  Severity     = @('Error', 'Warning')

  ExcludeRules = @(
    # セットアップの進み具合をコンソールに出すために使っている
    'PSAvoidUsingWriteHost'
    # 使い捨てのスクリプトの中の小さな関数に -WhatIf は要らない
    'PSUseShouldProcessForStateChangingFunctions'
  )

  Rules        = @{
    # セットアップは新しい PC では Windows PowerShell 5.1 で動くので、5.1 で使えない構文を禁止する
    PSUseCompatibleSyntax      = @{
      Enable         = $true
      TargetVersions = @('5.1', '7.0')
    }

    # 以下は整形（Invoke-Formatter）用
    PSPlaceOpenBrace           = @{
      Enable             = $true
      OnSameLine         = $true
      NewLineAfter       = $true
      IgnoreOneLineBlock = $true
    }
    PSPlaceCloseBrace          = @{
      Enable             = $true
      NewLineAfter       = $false
      IgnoreOneLineBlock = $true
      NoEmptyLineBefore  = $false
    }
    PSUseConsistentIndentation = @{
      Enable              = $true
      IndentationSize     = 2
      Kind                = 'space'
      PipelineIndentation = 'IncreaseIndentationForFirstPipeline'
    }
    PSUseConsistentWhitespace  = @{
      Enable          = $true
      CheckOpenBrace  = $true
      CheckOpenParen  = $true
      CheckOperator   = $false
      CheckSeparator  = $true
      CheckInnerBrace = $true
      CheckPipe       = $true
    }
    PSAlignAssignmentStatement = @{
      Enable         = $true
      CheckHashtable = $true
    }
  }
}
