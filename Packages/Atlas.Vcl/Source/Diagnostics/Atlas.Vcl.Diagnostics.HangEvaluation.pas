/// <summary>„Auswerten“ für die Knöpfe in „Problem melden“ und „Atlas-Diagnose“: im Hintergrund auswerten und
/// zeigen.</summary>
/// <remarks>
/// „Auswerten“ (#3636) für die Knöpfe im Dialog „Problem melden“ und im Fenster „Atlas-Diagnose“: wertet die Dateien
/// des Diagnosepakets im Hintergrund aus (TAtlasIdeHangAnalysis.Run) und zeigt danach das Ergebnis im Hauptthread. Die
/// IDE bleibt bedienbar; solange die Auswertung läuft, meldet BusyChanged dem Knopf „läuft“.
/// - Der Besitzer (Dialog, Diagnosemodus) hält die Auswertung und gibt sie mit sich frei; danach erreicht kein
///   Ergebnis mehr ihn oder seine Fenster (TAtlasBackgroundJobs verwirft es).
/// - Eine zweite Auswertung während der ersten wird abgelehnt (Start liefert False).</remarks>
unit Atlas.Vcl.Diagnostics.HangEvaluation;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.StdCtrls,
  Atlas.Plugin.Diagnostics.Package,
  Atlas.Plugin.Diagnostics.BackgroundJobs,
  Atlas.Plugin.Hangs.Analysis,
  Atlas.Text.TestSeam;

type
  /// <summary>Was „Auswerten“ braucht und wie es zeigt.</summary>
  TAtlasHangSetup = record
    /// <summary>Knopf zeigen (Einstellung diagnostics.hangAnalysis).</summary>
    Enabled: Boolean;
    /// <summary>known-hangs.json (TAtlasIdeHangAnalysis.KnownFile); '' = ohne Urteile.</summary>
    KnownFile: string;
    /// <summary>Webadresse eines Issues öffnen; nil = Browser über ShellExecute.</summary>
    OpenUrl: TProc<string>;
    /// <summary>Ergebnis zeigen; nil = eingebautes Fenster.</summary>
    Show: TProc<TAtlasHangOutcome>;
  end;

  TAtlasHangEvaluation = class
  public class var
    /// <summary>True: Start wertet sofort im aufrufenden Thread aus statt im Hintergrund (für Tests).</summary>
    [TestSeam]
    Synchronous: Boolean;
  private
    FSetup: TAtlasHangSetup;
    FBusyChanged: TProc<Boolean>;
    FWorker: TAtlasBackgroundJobs;
    FBusy: Boolean;
    /// <summary>Setzt den Zustand „läuft“ und meldet die Änderung.</summary>
    procedure SetBusy(AValue: Boolean);
    /// <summary>Ergebnis AOutcome im Hauptthread: Zustand zurücksetzen und das Ergebnis zeigen.</summary>
    procedure Deliver(const AOutcome: TAtlasHangOutcome);
    /// <summary>AWork im Hintergrund (oder sofort, mit Synchronous), danach das Ergebnis zeigen.</summary>
    function Launch(const AWork: TFunc<TAtlasHangOutcome>): Boolean;
  public
    /// <summary>ABusyChanged (darf nil sein) erfährt, wenn eine Auswertung beginnt (True) und wenn sie zu Ende ist.
    /// </summary>
    constructor Create(const ASetup: TAtlasHangSetup; const ABusyChanged: TProc<Boolean>);
    destructor Destroy; override;
    /// <summary>Wertet AFiles aus und zeigt das Ergebnis. False, wenn schon eine Auswertung läuft.</summary>
    function Start(const AFiles: TAtlasPackageFiles): Boolean;
    /// <summary>Baut die Dateien der Teile AParts aus AInput erst im Hintergrund und wertet sie aus (Fenster
    /// „Atlas-Diagnose“). False, wenn schon eine Auswertung läuft.</summary>
    function StartPackage(const AInput: TAtlasPackageInput; AParts: TAtlasPackageParts): Boolean;
    /// <summary>True, solange eine Auswertung läuft.</summary>
    property Busy: Boolean read FBusy;
    /// <summary>Rückrufe und Einstellungen der Auswertung.</summary>
    property Setup: TAtlasHangSetup read FSetup;
  end;

  /// <summary>Knopf „Auswerten“ samt Auswertung für einen Dialog (#3636): Der Klick wertet die Dateien aus, die der
  /// Besitzer gerade zeigt. Der Knopf ist gesperrt, solange nichts auszuwerten ist oder die Auswertung läuft; die
  /// Statuszeile sagt dann „läuft“. Der Besitzer gibt die Auswertung mit sich frei (zuerst, denn sie entstand nach
  /// Knopf und Zeile): Ein später fertiges Ergebnis erreicht ihn danach nicht mehr.</summary>
  TAtlasHangButton = class(TComponent)
  private
    FEvaluation: TAtlasHangEvaluation;
    FButton: TButton;
    FStatus: TLabel;
    FFiles: TFunc<TAtlasPackageFiles>;
    /// <summary>Klick auf den Knopf: startet die Auswertung.</summary>
    procedure ButtonClick(Sender: TObject);
    /// <summary>Zustand geändert: Knopf sperren bzw. freigeben; im Status „läuft“ zeigen bzw. wieder
    /// wegnehmen.</summary>
    procedure BusyChanged(ABusy: Boolean);
    /// <summary>True, wenn es Dateien zum Auswerten gibt.</summary>
    function HasFiles: Boolean;
  public
    /// <summary>AButton gehört dem Besitzer AOwner; AStatus (darf nil sein) zeigt „läuft“; AFiles liefert die Dateien
    /// des Pakets, wie sie in die ZIP-Datei kämen.</summary>
    constructor CreateHang(AOwner: TComponent; AButton: TButton; AStatus: TLabel; const ASetup: TAtlasHangSetup;
      const AFiles: TFunc<TAtlasPackageFiles>);
    destructor Destroy; override;
    /// <summary>Wertet die Dateien aus. False ohne Dateien oder während einer laufenden Auswertung.</summary>
    function Evaluate: Boolean;
    /// <summary>Knopf nach den Dateien freigeben oder sperren (nach jeder Änderung der Dateien).</summary>
    procedure Refresh;
    /// <summary>Der Knopf „Auswerten“.</summary>
    property Button: TButton read FButton;
    /// <summary>Die Auswertung hinter dem Knopf.</summary>
    property Evaluation: TAtlasHangEvaluation read FEvaluation;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Diagnostics.Strings,
  Atlas.Vcl.Diagnostics.Internals.HangResult;

{ TAtlasHangEvaluation }

constructor TAtlasHangEvaluation.Create(const ASetup: TAtlasHangSetup; const ABusyChanged: TProc<Boolean>);
begin
  inherited Create;
  FSetup := ASetup;
  FBusyChanged := ABusyChanged;
  FWorker := TAtlasBackgroundJobs.Create(HInstance, TAtlasFeature.Settings);
end;

destructor TAtlasHangEvaluation.Destroy;
begin
  // Vor dem Freigeben der Rückmeldung: Ein später fertiges Ergebnis erreicht uns nicht mehr.
  FBusyChanged := nil;
  FWorker.Free;
  inherited Destroy;
end;

procedure TAtlasHangEvaluation.SetBusy(AValue: Boolean);
begin
  FBusy := AValue;
  if Assigned(FBusyChanged) then
  begin
    FBusyChanged(AValue);
  end;
end;

procedure TAtlasHangEvaluation.Deliver(const AOutcome: TAtlasHangOutcome);
begin
  SetBusy(False);
  if Assigned(FSetup.Show) then
  begin
    FSetup.Show(AOutcome);
  end
  else
  begin
    TAtlasHangResultDialog.Execute(AOutcome, FSetup.OpenUrl);
  end;
end;

function TAtlasHangEvaluation.Launch(const AWork: TFunc<TAtlasHangOutcome>): Boolean;
var
  mOutcome: TAtlasHangOutcome;
begin
  Result := not FBusy;
  if not Result then
  begin
    Exit;
  end;
  SetBusy(True);
  if Synchronous then
  begin
    Deliver(AWork());
    Exit;
  end;
  if not FWorker.Run(
    procedure
    begin
      mOutcome := AWork();
    end,
    procedure
    begin
      Deliver(mOutcome);
    end) then
  begin
    // Nichts gestartet (das Plugin wird abgebaut): Es kommt kein Ergebnis mehr.
    SetBusy(False);
  end;
end;

function TAtlasHangEvaluation.Start(const AFiles: TAtlasPackageFiles): Boolean;
var
  mFiles: TAtlasPackageFiles;
  mKnown: string;
  mEnglish: Boolean;
begin
  // Der Hintergrund liest nur diese Kopien, nie Felder der Auswertung oder Steuerelemente.
  mFiles := Copy(AFiles);
  mKnown := FSetup.KnownFile;
  mEnglish := TAtlasStrings.Language = TAtlasLanguage.English;
  Result := Launch(
    function: TAtlasHangOutcome
    begin
      Result := TAtlasIdeHangAnalysis.Run(mFiles, mKnown, mEnglish);
    end);
end;

function TAtlasHangEvaluation.StartPackage(const AInput: TAtlasPackageInput; AParts: TAtlasPackageParts): Boolean;
var
  mInput: TAtlasPackageInput;
  mParts: TAtlasPackageParts;
  mKnown: string;
  mEnglish: Boolean;
begin
  mInput := AInput;
  mParts := AParts;
  mKnown := FSetup.KnownFile;
  mEnglish := TAtlasStrings.Language = TAtlasLanguage.English;
  Result := Launch(
    function: TAtlasHangOutcome
    begin
      Result := TAtlasIdeHangAnalysis.RunPackage(mInput, mParts, mKnown, mEnglish);
    end);
end;

{ TAtlasHangButton }

constructor TAtlasHangButton.CreateHang(AOwner: TComponent; AButton: TButton; AStatus: TLabel;
  const ASetup: TAtlasHangSetup; const AFiles: TFunc<TAtlasPackageFiles>);
begin
  inherited Create(AOwner);
  FButton := AButton;
  FStatus := AStatus;
  FFiles := AFiles;
  FEvaluation := TAtlasHangEvaluation.Create(ASetup, BusyChanged);
  FButton.OnClick := ButtonClick;
  FButton.Hint := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.HangEvalHint);
  FButton.ShowHint := True;
end;

destructor TAtlasHangButton.Destroy;
begin
  // Der Knopf lebt mit dem Besitzer, kann aber eine eigene Lebenszeit haben: nichts mehr an dieses Objekt hängen.
  FButton.OnClick := nil;
  FEvaluation.Free;
  inherited Destroy;
end;

function TAtlasHangButton.HasFiles: Boolean;
begin
  Result := Assigned(FFiles) and (Length(FFiles()) > 0);
end;

procedure TAtlasHangButton.ButtonClick(Sender: TObject);
begin
  Evaluate;
end;

procedure TAtlasHangButton.BusyChanged(ABusy: Boolean);
var
  mRunning: string;
begin
  mRunning := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.HangEvalRunning);
  FButton.Enabled := not ABusy and HasFiles;
  if FStatus = nil then
  begin
    Exit;
  end;
  if ABusy then
  begin
    FStatus.Caption := mRunning;
  end
  else if FStatus.Caption = mRunning then
  begin
    // Nur das eigene Zeichen „läuft“ wegnehmen, nicht, was der Dialog inzwischen sagt.
    FStatus.Caption := '';
  end;
end;

function TAtlasHangButton.Evaluate: Boolean;
begin
  Result := HasFiles and FEvaluation.Start(FFiles());
end;

procedure TAtlasHangButton.Refresh;
begin
  FButton.Enabled := not FEvaluation.Busy and HasFiles;
end;

end.
