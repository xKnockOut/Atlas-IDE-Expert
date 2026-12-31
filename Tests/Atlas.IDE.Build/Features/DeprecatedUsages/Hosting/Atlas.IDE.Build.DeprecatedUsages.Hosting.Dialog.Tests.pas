unit Atlas.IDE.Build.DeprecatedUsages.Hosting.Dialog.Tests;

// Dialog „Veraltete Aufrufe“ (#568): entsteht mit kleinster Eingabe und bekommt Fenster für sich und alle
// Steuerelemente (TAtlasDialogSmoke), zeigt je Symbol eine Zeile, bietet „Alle ersetzen“ nur bei eindeutigem Ersatz an
// und merkt sich ersetzte Gruppen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasDeprecatedDialogTests = class
  public
    [Test]
    procedure BuildsWithWindowAndShowsAllGroups;
    [Test]
    procedure ReplaceIsOnlyOfferedWithUnambiguousReplacement;
    [Test]
    procedure AppliedGroupStaysDoneAndIsNotReplacedTwice;
    [Test]
    procedure CancelledGroupStaysOpen;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.DeprecatedUsages.Contract,
  Atlas.IDE.Build.DeprecatedUsages.Providers.View,
  Atlas.IDE.Build.DeprecatedUsages.Hosting.Dialog,
  Atlas.Tests.DialogSmoke;

/// <summary>Die geprüfte Rechnung über ihren Vertrag, wie die Shell sie nutzt.</summary>
function Logic: IAtlasDeprecatedLogic;
begin
  Result := TAtlasDeprecatedUsagesReader.Create;
end;

const
  cAnswer =
    '{"summary":"x","files":2,"skipped":0,"groups":[' +
    '{"symbol":"OldCall","code":"W1000","message":"m","replacement":"NewCall","replaceable":true,"count":2,' +
    '"usages":[{"file":"A.pas","line":3,"column":5,"source":"index"},' +
    '{"file":"B.pas","line":9,"column":1,"source":"build"}],"edit":{"changes":{}}},' +
    '{"symbol":"Other","code":"W1000","message":"m","replacement":"","replaceable":false,"count":1,' +
    '"usages":[{"file":"A.pas","line":7,"column":2,"source":"index"}]}]}';

function Sample: TAtlasDeprecatedAnswer;
begin
  Assert.IsTrue(Logic.Read(cAnswer, Result), 'Antwort lesbar');
end;

{ TAtlasDeprecatedDialogTests }

procedure TAtlasDeprecatedDialogTests.BuildsWithWindowAndShowsAllGroups;
var
  mDialog: TAtlasDeprecatedDialog;
begin
  mDialog := TAtlasDeprecatedDialog.CreateDialog(nil, 'App.dproj', Sample);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(2, Integer(Length(mDialog.Answer.Groups)));
    mDialog.SelectGroup(0);
    Assert.AreEqual(2, mDialog.UsageRowCount);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasDeprecatedDialogTests.ReplaceIsOnlyOfferedWithUnambiguousReplacement;
var
  mDialog: TAtlasDeprecatedDialog;
begin
  mDialog := TAtlasDeprecatedDialog.CreateDialog(nil, 'App.dproj', Sample);
  try
    mDialog.OnReplace :=
      function(const AGroup: TAtlasDeprecatedGroup): TAtlasDeprecatedOutcome
      begin
        Result := TAtlasDeprecatedOutcome.Applied;
      end;
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SelectGroup(0);
    Assert.IsTrue(mDialog.CanReplaceSelected);
    mDialog.SelectGroup(1);
    Assert.IsFalse(mDialog.CanReplaceSelected);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasDeprecatedDialogTests.AppliedGroupStaysDoneAndIsNotReplacedTwice;
var
  mDialog: TAtlasDeprecatedDialog;
  mCalls: Integer;
begin
  mCalls := 0;
  mDialog := TAtlasDeprecatedDialog.CreateDialog(nil, 'App.dproj', Sample);
  try
    mDialog.OnReplace :=
      function(const AGroup: TAtlasDeprecatedGroup): TAtlasDeprecatedOutcome
      begin
        Inc(mCalls);
        Result := TAtlasDeprecatedOutcome.Applied;
      end;
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SelectGroup(0);
    mDialog.ReplaceSelected;
    Assert.IsTrue(mDialog.ReplacedAny);
    Assert.IsFalse(mDialog.CanReplaceSelected);
    mDialog.ReplaceSelected;
    Assert.AreEqual(1, mCalls);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasDeprecatedDialogTests.CancelledGroupStaysOpen;
var
  mDialog: TAtlasDeprecatedDialog;
begin
  mDialog := TAtlasDeprecatedDialog.CreateDialog(nil, 'App.dproj', Sample);
  try
    mDialog.OnReplace :=
      function(const AGroup: TAtlasDeprecatedGroup): TAtlasDeprecatedOutcome
      begin
        Result := TAtlasDeprecatedOutcome.Cancelled;
      end;
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SelectGroup(0);
    mDialog.ReplaceSelected;
    Assert.IsFalse(mDialog.ReplacedAny);
    Assert.IsTrue(mDialog.CanReplaceSelected);
  finally
    mDialog.Free;
  end;
end;

end.
