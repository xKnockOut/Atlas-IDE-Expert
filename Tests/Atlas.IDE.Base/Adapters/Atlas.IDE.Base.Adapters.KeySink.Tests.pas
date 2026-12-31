unit Atlas.IDE.Base.Adapters.KeySink.Tests;

// Tasten der Module: Konfliktprüfung und Vorrang kommen richtig in der Tastenliste an.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.EditorKeys;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasEditorKeySinkAdapterTests = class
  private
    FLog: string;
    FSink: IAtlasEditorKeySink;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Angabe prüft die Liste auf Konflikte.</summary>
    [Test]
    procedure AttemptChecksByDefault;
    /// <summary>Der eigene Vorrang geht nicht als Konfliktprüfung durch und umgekehrt.</summary>
    [Test]
    procedure PriorityIsNotCheck;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Adapters.KeySink;

{ TAtlasEditorKeySinkAdapterTests }

procedure TAtlasEditorKeySinkAdapterTests.Setup;
var
  mHooks: TAtlasEditorKeySinkHooks;
begin
  FLog := '';
  mHooks.AddKey :=
    procedure(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string; const AProc: TProc)
    begin
      FLog := FLog + Format('Taste %d %s;', [AKey, AWhat]);
    end;
  mHooks.AddPriorityKey :=
    procedure(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string; const AProc: TProc; APriority: Boolean)
    begin
      FLog := FLog + Format('Vorrang %d %s %d;', [AKey, AWhat, Ord(APriority)]);
    end;
  mHooks.AddAttemptKey :=
    procedure(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string; const AAttempt: TFunc<Boolean>;
      AFlag: Boolean)
    begin
      FLog := FLog + Format('Versuch %d %s %d;', [AKey, AWhat, Ord(AFlag)]);
    end;
  mHooks.AddPriorityAttemptKey :=
    procedure(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string; const AAttempt: TFunc<Boolean>;
      AFlag: Boolean)
    begin
      FLog := FLog + Format('Versuch mit Vorrang %d %s %d;', [AKey, AWhat, Ord(AFlag)]);
    end;
  FSink := TAtlasEditorKeySinkAdapter.Create(mHooks);
end;

procedure TAtlasEditorKeySinkAdapterTests.TearDown;
begin
  FSink := nil;
  FLog := '';
end;

procedure TAtlasEditorKeySinkAdapterTests.AttemptChecksByDefault;
begin
  FSink.AddAttemptKey(Default(TAtlasFeature), 1, 'a', nil);
  FSink.AddAttemptKey(Default(TAtlasFeature), 2, 'b', nil, False);
  Assert.AreEqual('Versuch 1 a 1;Versuch 2 b 0;', FLog);
end;

procedure TAtlasEditorKeySinkAdapterTests.PriorityIsNotCheck;
begin
  FSink.AddKey(Default(TAtlasFeature), 1, 'a', nil);
  FSink.AddPriorityKey(Default(TAtlasFeature), 2, 'b', nil, True);
  FSink.AddPriorityAttemptKey(Default(TAtlasFeature), 3, 'c', nil, False);
  Assert.AreEqual('Taste 1 a;Vorrang 2 b 1;Versuch mit Vorrang 3 c 0;', FLog);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasEditorKeySinkAdapterTests);

end.
