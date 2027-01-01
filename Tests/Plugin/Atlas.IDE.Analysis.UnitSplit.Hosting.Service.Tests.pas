/// <summary>Tests des Ablaufs „Unit aufteilen“ (TAtlasIdeUnitSplit) ohne IDE und Server.</summary>
unit Atlas.IDE.Analysis.UnitSplit.Hosting.Service.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Analysis.UnitSplit.Contract,
  Atlas.IDE.Analysis.UnitSplit.Hosting.Service;

type
  /// <summary>Änderungen am Code ohne Editor: zählt nur den Abgleich der Puffer.</summary>
  TFakeSplitCodeEdits = class(TInterfacedObject, IAtlasCodeEdits)
  private
    /// <summary>So oft wurden die offenen Puffer abgeglichen.</summary>
    FSynced: Integer;
  public
    /// <inheritdoc/>
    function Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
      const AAction: string): Atlas.IDE.Base.Foundation.CodeEdits.TAtlasWorkspaceEditResult;
    /// <inheritdoc/>
    function CurrentText(const AFileName: string): string;
    /// <inheritdoc/>
    procedure SyncOpenBuffers;
    /// <inheritdoc/>
    function Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean;
  end;

  /// <summary>Der Ablauf gehört seinem Besitzer: Antworten nach dem Freigeben erreichen ihn nicht mehr.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Analysis')]
  TAtlasIdeUnitSplitTests = class
  private
    /// <summary>Änderungen am Code.</summary>
    FCodeEdits: TFakeSplitCodeEdits;
    /// <summary>Hält FCodeEdits.</summary>
    FCodeEditsRef: IAtlasCodeEdits;
    /// <summary>Unit im Editor.</summary>
    FFileName: string;
    /// <summary>Gesendete Befehle.</summary>
    FSent: Integer;
    /// <summary>Gezeigte Meldungen.</summary>
    FMessages: Integer;
    /// <summary>Empfänger der letzten Antwort.</summary>
    FDone: TProc<string>;
    /// <summary>Prüfling.</summary>
    FSplit: TAtlasIdeUnitSplit;
    /// <summary>Nimmt Befehle an und merkt sich den Empfänger der Antwort.</summary>
    function Run(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
    /// <summary>Unit im Editor.</summary>
    function ActiveFile: string;
    /// <summary>Zählt eine Meldung.</summary>
    procedure Message(AText: string);
    /// <summary>Neuer Ablauf mit den Diensten des Tests.</summary>
    function NewSplit: TAtlasIdeUnitSplit;
  public
    /// <summary>Dienste und Prüfling anlegen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Alles freigeben und leeren.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Unit im Editor kommt nur eine Meldung.</summary>
    [Test]
    procedure WithoutUnitOnlyTellsSo;
    /// <summary>Der Server rechnet mit dem Stand im Editor; ein zweiter Aufruf wartet auf die Antwort.</summary>
    [Test]
    procedure AsksOnceWithSyncedBuffers;
    /// <summary>Ohne Antwort meldet der Ablauf das und lässt sich neu starten.</summary>
    [Test]
    procedure EmptyAnswerAllowsANewRun;
    /// <summary>Eine Antwort nach dem Freigeben tut nichts; auch ein neuer Ablauf (oft an derselben Adresse) bekommt
    /// sie nicht.</summary>
    [Test]
    procedure AnswerAfterFreeReachesNobody;
  end;

implementation

uses
  Atlas.IDE.Analysis.UnitSplit.Providers.Protocol;

{ TFakeSplitCodeEdits }

function TFakeSplitCodeEdits.Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
  const AAction: string): Atlas.IDE.Base.Foundation.CodeEdits.TAtlasWorkspaceEditResult;
begin
  Result := Default(Atlas.IDE.Base.Foundation.CodeEdits.TAtlasWorkspaceEditResult);
end;

function TFakeSplitCodeEdits.CurrentText(const AFileName: string): string;
begin
  Result := '';
end;

procedure TFakeSplitCodeEdits.SyncOpenBuffers;
begin
  Inc(FSynced);
end;

function TFakeSplitCodeEdits.Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean;
begin
  Result := False;
end;

{ TAtlasIdeUnitSplitTests }

procedure TAtlasIdeUnitSplitTests.Setup;
begin
  FFileName := 'C:\Projekt\Gross.pas';
  FSent := 0;
  FMessages := 0;
  FCodeEdits := TFakeSplitCodeEdits.Create;
  FCodeEditsRef := FCodeEdits;
  FSplit := NewSplit;
end;

function TAtlasIdeUnitSplitTests.NewSplit: TAtlasIdeUnitSplit;
var
  mServices: TAtlasUnitSplitServices;
begin
  mServices := Default(TAtlasUnitSplitServices);
  mServices.Run := Run;
  mServices.Protocol := TAtlasUnitSplitProtocol.Create;
  mServices.CodeEdits := FCodeEditsRef;
  mServices.ActiveFile := ActiveFile;
  mServices.Message := Message;
  Result := TAtlasIdeUnitSplit.Create(mServices);
end;

procedure TAtlasIdeUnitSplitTests.TearDown;
begin
  FreeAndNil(FSplit);
  FDone := nil;
  FCodeEdits := nil;
  FCodeEditsRef := nil;
  FFileName := '';
end;

function TAtlasIdeUnitSplitTests.Run(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
  const ADone: TProc<string>): Boolean;
begin
  Inc(FSent);
  FDone := ADone;
  Result := True;
end;

function TAtlasIdeUnitSplitTests.ActiveFile: string;
begin
  Result := FFileName;
end;

procedure TAtlasIdeUnitSplitTests.Message(AText: string);
begin
  Inc(FMessages);
end;

procedure TAtlasIdeUnitSplitTests.WithoutUnitOnlyTellsSo;
begin
  FFileName := '';
  FSplit.Execute;
  Assert.AreEqual(0, FSent, 'gesendet');
  Assert.AreEqual(1, FMessages, 'Meldungen');
end;

procedure TAtlasIdeUnitSplitTests.AsksOnceWithSyncedBuffers;
begin
  FSplit.Execute;
  FSplit.Execute;
  Assert.AreEqual(1, FSent, 'gesendet');
  Assert.AreEqual(1, FCodeEdits.FSynced, 'abgeglichen');
  Assert.AreEqual(0, FMessages, 'Meldungen');
end;

procedure TAtlasIdeUnitSplitTests.EmptyAnswerAllowsANewRun;
begin
  FSplit.Execute;
  FDone('');
  Assert.AreEqual(1, FMessages, 'Meldungen');
  FSplit.Execute;
  Assert.AreEqual(2, FSent, 'gesendet');
end;

procedure TAtlasIdeUnitSplitTests.AnswerAfterFreeReachesNobody;
var
  mOld: TProc<string>;
begin
  FSplit.Execute;
  mOld := FDone;
  FreeAndNil(FSplit);
  FSplit := NewSplit;
  FSplit.Execute;
  mOld('');
  Assert.AreEqual(0, FMessages, 'Meldungen');
  Assert.AreEqual(2, FSent, 'gesendet');
end;

end.
