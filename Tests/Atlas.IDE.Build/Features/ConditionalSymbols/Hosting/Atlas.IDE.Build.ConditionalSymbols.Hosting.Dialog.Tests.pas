unit Atlas.IDE.Build.ConditionalSymbols.Hosting.Dialog.Tests;

// Dialog „Bedingte Symbole“ (#572): entsteht mit kleinster Eingabe und bekommt Fenster für sich und alle
// Steuerelemente (TAtlasDialogSmoke), zeigt je Symbol mit Befund eine Zeile, auf Wunsch alle, nennt Befund und
// Herkunft in Worten und springt zur ersten Abfrage bzw. Definition.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasConditionalSymbolsDialogTests = class
  public
    [Test]
    procedure BuildsWithWindowAndShowsOnlyFindings;
    [Test]
    procedure EmptyReportBuildsToo;
    [Test]
    procedure StatusAndSetByAreNamed;
    [Test]
    procedure JumpGoesToTheFirstQueryOrTheDefinition;
    [Test]
    procedure SymbolWithoutPlaceDoesNotJump;
    [Test]
    procedure SetReportReplacesTheRows;
    /// <summary>Misslingt „Aktualisieren“, steht der Fehler statt „wird gelesen“ da, die Zeilen bleiben
    /// (#4569).</summary>
    [Test]
    procedure ErrorReplacesReadingAndKeepsTheRows;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.ConditionalSymbols.Contract,
  Atlas.IDE.Build.ConditionalSymbols.Providers.View,
  Atlas.IDE.Build.ConditionalSymbols.Hosting.Dialog,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Tests.DialogSmoke;

/// <summary>Die geprüfte Rechnung über ihren Vertrag, wie die Shell sie nutzt.</summary>
function Logic: IAtlasConditionalLogic;
begin
  Result := TAtlasConditionalReader.Create;
end;

const
  cReport =
    '{"format":1,"project":"C:\\P\\App.dproj","columns":["Basis","Debug, Win32"],"files":2,"issueCount":3,' +
    '"uncertain":false,"symbols":[' +
    '{"name":"APP","status":"unused","queries":0,"unknownQueries":0,"definitions":0,"compiler":false,' +
    '"external":false,"projectColumns":["Basis","Debug, Win32"],"queryPlaces":[],"definitionPlaces":[]},' +
    '{"name":"DEBGU","status":"unknown","queries":1,"unknownQueries":1,"definitions":0,"compiler":false,' +
    '"external":false,"projectColumns":[],"queryPlaces":[{"file":"C:\\P\\Main.pas","line":9,"column":9}],' +
    '"definitionPlaces":[]},' +
    '{"name":"MSWINDOWS","status":"ok","queries":2,"unknownQueries":0,"definitions":0,"compiler":true,' +
    '"external":false,"projectColumns":[],"queryPlaces":[{"file":"C:\\P\\Main.pas","line":15,"column":9}],' +
    '"definitionPlaces":[]},' +
    '{"name":"NIE_GEFRAGT","status":"unused","queries":0,"unknownQueries":0,"definitions":1,"compiler":false,' +
    '"external":false,"projectColumns":[],"queryPlaces":[],"definitionPlaces":[{"file":"C:\\P\\Main.pas",' +
    '"line":17,"column":10}]}]}';

type
  /// <summary>Was die Haken des Dialogs gesehen haben.</summary>
  TCalls = class
  public
    Opened: TArray<TAtlasConditionalPlace>;
    Reloads: Integer;
  end;

function Sample: TAtlasConditionalReport;
begin
  Assert.IsTrue(Logic.Read(cReport, Result), 'Bericht lesbar');
end;

function HooksOf(ACalls: TCalls): TAtlasConditionalDialogHooks;
begin
  Result := Default(TAtlasConditionalDialogHooks);
  Result.Open :=
    procedure(const APlace: TAtlasConditionalPlace)
    begin
      ACalls.Opened := ACalls.Opened + [APlace];
    end;
  Result.Reload :=
    procedure
    begin
      Inc(ACalls.Reloads);
    end;
end;

function NewDialog(ACalls: TCalls): TAtlasConditionalDialog;
begin
  Result := TAtlasConditionalDialog.CreateDialog(nil, 'C:\P\App.dproj', Sample, HooksOf(ACalls));
  TAtlasDialogSmoke.Realize(Result);
end;

{ TAtlasConditionalSymbolsDialogTests }

procedure TAtlasConditionalSymbolsDialogTests.BuildsWithWindowAndShowsOnlyFindings;
var
  mCalls: TCalls;
  mDialog: TAtlasConditionalDialog;
begin
  mCalls := TCalls.Create;
  mDialog := NewDialog(mCalls);
  try
    Assert.AreEqual(3, Integer(Length(mDialog.Rows)), 'APP, DEBGU und NIE_GEFRAGT; MSWINDOWS ist in Ordnung');
  finally
    mDialog.Free;
    mCalls.Free;
  end;
end;

procedure TAtlasConditionalSymbolsDialogTests.EmptyReportBuildsToo;
var
  mDialog: TAtlasConditionalDialog;
begin
  mDialog := TAtlasConditionalDialog.CreateDialog(nil, 'C:\P\App.dproj', Default(TAtlasConditionalReport),
    Default(TAtlasConditionalDialogHooks));
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreEqual(0, Integer(Length(mDialog.Rows)));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasConditionalSymbolsDialogTests.StatusAndSetByAreNamed;
var
  mCalls: TCalls;
  mDialog: TAtlasConditionalDialog;
begin
  mCalls := TCalls.Create;
  mDialog := NewDialog(mCalls);
  try
    Assert.AreEqual('nie abgefragt', mDialog.StatusText(0));
    Assert.AreEqual('unbekannt', mDialog.StatusText(1));
    Assert.AreEqual('Projektoptionen (alle Konfigurationen)', mDialog.SetByText(0));
    Assert.AreEqual('–', mDialog.SetByText(1), 'nirgends gesetzt');
    Assert.AreEqual('{$DEFINE} (1)', mDialog.SetByText(2));
    Assert.AreEqual('', mDialog.StatusText(9));
  finally
    mDialog.Free;
    mCalls.Free;
  end;
end;

procedure TAtlasConditionalSymbolsDialogTests.JumpGoesToTheFirstQueryOrTheDefinition;
var
  mCalls: TCalls;
  mDialog: TAtlasConditionalDialog;
begin
  mCalls := TCalls.Create;
  mDialog := NewDialog(mCalls);
  try
    mDialog.SelectRow(1);
    mDialog.JumpToSelected;
    Assert.AreEqual(1, Integer(Length(mCalls.Opened)));
    Assert.AreEqual(9, mCalls.Opened[0].Line);
    mDialog.SelectRow(2);
    mDialog.JumpToSelected;
    Assert.AreEqual(17, mCalls.Opened[1].Line, 'ohne Abfrage zur Definition');
    mDialog.JumpToDefinition;
    Assert.AreEqual(3, Integer(Length(mCalls.Opened)));
  finally
    mDialog.Free;
    mCalls.Free;
  end;
end;

procedure TAtlasConditionalSymbolsDialogTests.SymbolWithoutPlaceDoesNotJump;
var
  mCalls: TCalls;
  mDialog: TAtlasConditionalDialog;
begin
  mCalls := TCalls.Create;
  mDialog := NewDialog(mCalls);
  try
    mDialog.SelectRow(0);
    mDialog.JumpToSelected;
    mDialog.JumpToDefinition;
    Assert.AreEqual(0, Integer(Length(mCalls.Opened)), 'APP gibt es nur in den Projektoptionen');
  finally
    mDialog.Free;
    mCalls.Free;
  end;
end;

procedure TAtlasConditionalSymbolsDialogTests.ErrorReplacesReadingAndKeepsTheRows;
const
  cError = 'Server läuft nicht';
var
  mCalls: TCalls;
  mDialog: TAtlasConditionalDialog;
  mIndex, mFound: Integer;
begin
  mCalls := TCalls.Create;
  mDialog := TAtlasConditionalDialog.CreateDialog(nil, 'C:\P\App.dproj', Sample, HooksOf(mCalls));
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.ShowError(cError);
    mFound := 0;
    for mIndex := 0 to mDialog.ComponentCount - 1 do
    begin
      if (mDialog.Components[mIndex] is TAtlasNoteLabel) and
        (TAtlasNoteLabel(mDialog.Components[mIndex]).Caption = cError) then
      begin
        Inc(mFound);
        Assert.IsTrue(TAtlasNoteLabel(mDialog.Components[mIndex]).Kind = TAtlasSignalKind.Error, 'als Fehler');
      end;
    end;
    Assert.AreEqual(1, mFound, 'Fehler sichtbar');
    Assert.AreEqual(3, Integer(Length(mDialog.Rows)), 'die Zeilen bleiben');
  finally
    mDialog.Free;
    mCalls.Free;
  end;
end;

procedure TAtlasConditionalSymbolsDialogTests.SetReportReplacesTheRows;
var
  mCalls: TCalls;
  mDialog: TAtlasConditionalDialog;
  mReport: TAtlasConditionalReport;
begin
  mCalls := TCalls.Create;
  mDialog := NewDialog(mCalls);
  try
    mReport := Sample;
    mReport.Symbols := [mReport.Symbols[1]];
    mDialog.SetReport(mReport);
    Assert.AreEqual(1, Integer(Length(mDialog.Rows)));
    Assert.AreEqual('unbekannt', mDialog.StatusText(0));
  finally
    mDialog.Free;
    mCalls.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasConditionalSymbolsDialogTests);

end.
