unit Editing.Composition.Completion.Tests;

// Beiträge von Editing zur Vervollständigung: jede Quelle an ihrer Stelle, Einstellungen der Refactorings.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Completion.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Tests.ShellPartBench,
  Editing.CompletionSources;

type
  [TestFixture]
  TEditingCompletionCompositionTests = class
  private
    FBench: TShellPartBench;
    /// <summary>Lässt die Quellen an ASlot im Text AText bei APosition mit ATrigger laufen; ATitle ist der erste
    /// Eintrag der Antwort.</summary>
    function Run(ASlot: TCompletionSlot; const AText: string; const APosition: TTextPosition; const ATrigger: string;
      out ATitle: string): TCompletionOutcome;
    /// <summary>Prüft die Änderungen aus AWithEdits für „with auflösen“, an- und abgeschaltet.</summary>
    procedure CheckWithEdits(const AWithEdits: TEditingWithEditsFunc);
    /// <summary>refactoring.createMethod und refactoring.resolveWith auf AOn.</summary>
    procedure Switch(AOn: Boolean);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>refactoring.createMethod (#472) schaltet „Methode anlegen“.</summary>
    [Test]
    procedure CreateMethodFollowsSetting;
    [Test]
    procedure SlashOffersCommands;
    /// <summary>refactoring.resolveWith (#50) schaltet die Änderungen für „with auflösen“.</summary>
    [Test]
    procedure WithEditsFollowSetting;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Completion.Answer,
  Atlas.Common.Completion.Request,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.Contract,
  Atlas.Common.Semantics.NameResolver,
  Editing.Composition.Completion,
  Editing.Contract;

const
  cFile = 'C:\P\U.pas';
  cCall = 'unit U;'#10'interface'#10'implementation'#10'procedure Haupt;'#10'begin'#10'  Rechne(1);'#10'end;'#10'end.';
  cSlash = 'unit U;'#10'interface'#10'implementation'#10'procedure Haupt;'#10'begin'#10'  /'#10'end;'#10'end.';
  cWith = 'unit U;'#10'interface'#10'type'#10'  TPunkt = class'#10'  public'#10'    X: Integer;'#10'  end;'#10 +
    'implementation'#10'procedure Haupt(APunkt: TPunkt);'#10'begin'#10'  with APunkt do'#10'  begin'#10'    X := 1;'#10 +
    '  end;'#10'end;'#10'end.';

/// <summary>Schnellbefehle alle an, keine Regeln.</summary>
function SlashServices: TSlashCompletionServices;
begin
  Result := Default(TSlashCompletionServices);
  Result.CommandsFor :=
    function(const AUri: string; out ADisabled: TArray<string>): Boolean
    begin
      ADisabled := nil;
      Result := True;
    end;
end;

{ TEditingCompletionCompositionTests }

procedure TEditingCompletionCompositionTests.Setup;
begin
  FBench := TShellPartBench.Create;
end;

procedure TEditingCompletionCompositionTests.TearDown;
begin
  FreeAndNil(FBench);
end;

procedure TEditingCompletionCompositionTests.Switch(AOn: Boolean);
var
  mSettings: TRefactoringSettings;
begin
  mSettings := FBench.Settings;
  mSettings.CreateMethod := AOn;
  mSettings.ResolveWith := AOn;
  FBench.Settings := mSettings;
end;

function TEditingCompletionCompositionTests.Run(ASlot: TCompletionSlot; const AText: string;
  const APosition: TTextPosition; const ATrigger: string; out ATitle: string): TCompletionOutcome;
var
  mSources: TCompletionSources;
  mRequest: TCompletionRequest;
  mAnswer: TCompletionAnswer;
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
begin
  ATitle := '';
  mSources := nil;
  mRequest := nil;
  mAnswer := nil;
  mTree := nil;
  mResolver := nil;
  try
    mSources := TCompletionSources.Create;
    TEditingCompletionComposition.AddSources(mSources, FBench.EditingServices, SlashServices);
    mAnswer := TCompletionAnswer.Create;
    mTree := TSyntaxTreeCache.Parse(AText);
    mResolver := TNameResolver.Create(FBench.Index);
    mRequest := TCompletionRequest.Create(AText, cFile, APosition);
    mRequest.Tree := mTree;
    mRequest.Resolver := mResolver;
    mRequest.Trigger := ATrigger;
    Result := mSources.Run(ASlot, mRequest, mAnswer);
    if Length(mAnswer.Exclusive.Items) > 0 then
    begin
      ATitle := mAnswer.Exclusive.Items[0].Name;
    end;
  finally
    mRequest.Free;
    mResolver.Free;
    mTree.Free;
    mAnswer.Free;
    mSources.Free;
  end;
end;

procedure TEditingCompletionCompositionTests.CreateMethodFollowsSetting;
var
  mTitle: string;
begin
  Switch(True);
  Run(TCompletionSlot.CreateMethod, cCall, TTextPosition.Create(5, 9), '(', mTitle);
  Assert.Contains(mTitle, 'Rechne');
  Switch(False);
  Run(TCompletionSlot.CreateMethod, cCall, TTextPosition.Create(5, 9), '(', mTitle);
  Assert.AreEqual('', mTitle);
end;

procedure TEditingCompletionCompositionTests.SlashOffersCommands;
var
  mTitle: string;
begin
  Assert.AreEqual<TCompletionOutcome>(TCompletionOutcome.Answered,
    Run(TCompletionSlot.Slash, cSlash, TTextPosition.Create(5, 3), '/', mTitle));
  Assert.AreNotEqual('', mTitle);
end;

procedure TEditingCompletionCompositionTests.WithEditsFollowSetting;
begin
  FBench.AddUnit(cFile, cWith);
  CheckWithEdits(TEditingCompletionComposition.WithEdits(FBench.EditingServices));
  CheckWithEdits(TEditingCompletionSources.WithEdits(FBench.EditingServices));
end;

procedure TEditingCompletionCompositionTests.CheckWithEdits(const AWithEdits: TEditingWithEditsFunc);
var
  mRequest: TCompletionRequest;
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mEdits: TArray<TTextEdit>;
begin
  mRequest := nil;
  mResolver := nil;
  mTree := TSyntaxTreeCache.Parse(cWith);
  try
    mResolver := TNameResolver.Create(FBench.Index);
    mRequest := TCompletionRequest.Create(cWith, cFile, TTextPosition.Create(10, 4));
    mRequest.Tree := mTree;
    mRequest.Resolver := mResolver;
    Switch(True);
    Assert.IsTrue(AWithEdits(mRequest, mEdits));
    Assert.IsTrue(Length(mEdits) > 0);
    Switch(False);
    Assert.IsFalse(AWithEdits(mRequest, mEdits));
    Assert.AreEqual(0, Integer(Length(mEdits)));
  finally
    mRequest.Free;
    mResolver.Free;
    mTree.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TEditingCompletionCompositionTests);

end.
