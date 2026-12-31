/// <summary>Strg+Umschalt+K für schnelle Lesezeichen neben den Faltungsakkorden der IDE.</summary>
/// <remarks>
/// Strg+Umschalt+K für schnelle Lesezeichen (#1104) neben den Faltungsakkorden der IDE (Strg+Umschalt+K, dann U, E, A,
/// T, O …):
/// - Die Tastaturbindung von Atlas nimmt nur den ersten Teil (Pressed) und wartet bookmarks.quick.chordWait ms. Solange
///   hört das Objekt am gemeinsamen Tastatur-Hook (TAtlasKeyHook) auf die nächste Taste.
/// - Ein Faltungsbuchstabe in der Wartezeit (TAtlasQuickInput.Chord = PassOn): Der Buchstabe wird geschluckt, und Atlas
///   schickt Strg+Umschalt+K und den Buchstaben erneut in die Eingabe (SendInput). Den wiederholten ersten Teil lässt
///   die Bindung durch (krNextProc), so dass die IDE den ganzen Akkord wie ohne Atlas sieht.
/// - Zeitüberschreitung oder eine andere Taste: Lesezeichen setzen bzw. entfernen (QuickToggle); die andere Taste läuft
///   danach normal weiter.
/// - Lässt sich die Folge nicht weitergeben, meldet Atlas das in der Meldungsansicht.
/// Das Objekt lebt so lange wie die Spalte der schnellen Lesezeichen; Lesezeichen und Meldungen reicht die Shell beim
/// Erzeugen herein. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Hosting.QuickChord;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.ExtCtrls,
  Atlas.ToolsApi.Keys.Hook,
  Atlas.IDE.Bookmarks.Marks.Contract;

type
  /// <summary>Gültigkeit eingereihter Rückrufe; überlebt den Akkord, damit ein Rückruf sie auch nach dessen Freigabe
  /// fragen kann.</summary>
  IAtlasQuickChordRound = interface
    ['{1BCE6AC8-6785-46B4-9656-10F5E724ADF7}']
    /// <summary>Gelten die Rückrufe dieser Runde noch?</summary>
    function Valid: Boolean;
    /// <summary>Rückrufe dieser Runde verwerfen.</summary>
    procedure Cancel;
  end;

  /// <summary>Erster Teil des Akkords: wartet auf die nächste Taste und entscheidet danach zwischen Lesezeichen und
  /// Faltung.</summary>
  TAtlasIdeQuickChord = class(TAtlasKeyClient)
  private
    FBase: TAtlasMarksBase;
    FAccess: IAtlasMarksAccess;
    FRound: IAtlasQuickChordRound;
    FTimer: TTimer;
    FWaiting: Boolean;
    FStarted: UInt64;
    FBaseKey: Word;
    /// <summary>Wann Atlas den ersten Teil selbst gesendet hat; 0 = nicht.</summary>
    FPassAt: UInt64;
    /// <summary>Beendet das Warten nach Ablauf der Wartezeit.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Beginnt zu warten und hört am Tastatur-Hook mit.</summary>
    procedure Start;
    /// <summary>Beendet das Warten und meldet sich vom Tastatur-Hook ab.</summary>
    procedure Finish;
    /// <summary>Reiht das Ende des Wartens mit Setzen bzw. Entfernen des Lesezeichens ein (aus dem Hook).</summary>
    procedure QueueFinish;
    /// <summary>Reiht Setzen bzw. Entfernen des Lesezeichens ein.</summary>
    procedure QueueToggle;
    /// <summary>Schickt den ersten Teil und AKey an die IDE.</summary>
    procedure PassOn(AKey: Word);
  protected
    /// <inheritdoc/>
    function WantsKey(AKey: Word; AShift: TShiftState): Boolean; override;
    /// <inheritdoc/>
    procedure HandleKey(AKey: Word; AShift: TShiftState); override;
  public
    /// <summary>Akkord, der über AAccess Lesezeichen setzt und über ABase meldet.</summary>
    constructor Create(const ABase: TAtlasMarksBase; const AAccess: IAtlasMarksAccess);
    /// <summary>Warten abbrechen und vom Tastatur-Hook abmelden; Eingereihtes läuft nicht mehr.</summary>
    destructor Destroy; override;
    /// <summary>Aus der Tastaturbindung beim ersten Teil: True = Atlas übernimmt (krHandled), False = an die
    /// nächste Bindung (die eigene Weitergabe des Akkords).</summary>
    function Pressed: Boolean;
    /// <summary>Halb gedrückten Akkord vergessen (bookmarks.quick ausgeschaltet); danach wieder verwendbar.</summary>
    procedure Cancel;
  end;

implementation

uses
  Winapi.Windows,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Bookmarks.Marks.Hosting.QuickInput,
  Atlas.IDE.Bookmarks.Marks.Hosting.Texts,
  Atlas.Plugin.Settings.Access;

const
  /// <summary>Nach dem Wartezeitende des Tastatur-Hooks: vor den Fenstern von Atlas gefragt.</summary>
  cChordPriority = -10;
  /// <summary>So lange gilt ein selbst gesendeter erster Teil als „durchlassen“.</summary>
  cPassMs = 1000;
  // Takt, in dem der Akkord auf das Ende der Wartezeit prüft.
  cTickMs = 50;

type
  /// <summary>Eine Runde: gilt, bis der Akkord sie verwirft.</summary>
  TRound = class(TInterfacedObject, IAtlasQuickChordRound)
  private
    FCancelled: Boolean;
  public
    /// <inheritdoc/>
    function Valid: Boolean;
    /// <inheritdoc/>
    procedure Cancel;
  end;

/// <summary>Umschalttasten des ersten Teils AShortCut, die der Benutzer nicht mehr hält.</summary>
function ReleasedModifiers(AShortCut: Word): TArray<Word>;
begin
  Result := nil;
  if ((AShortCut and scCtrl) <> 0) and (GetKeyState(VK_CONTROL) >= 0) then
  begin
    Result := Result + [VK_CONTROL];
  end;
  if ((AShortCut and scShift) <> 0) and (GetKeyState(VK_SHIFT) >= 0) then
  begin
    Result := Result + [VK_SHIFT];
  end;
  if ((AShortCut and scAlt) <> 0) and (GetKeyState(VK_MENU) >= 0) then
  begin
    Result := Result + [VK_MENU];
  end;
end;

{ TRound }

function TRound.Valid: Boolean;
begin
  Result := not FCancelled;
end;

procedure TRound.Cancel;
begin
  FCancelled := True;
end;

{ TAtlasIdeQuickChord }

constructor TAtlasIdeQuickChord.Create(const ABase: TAtlasMarksBase; const AAccess: IAtlasMarksAccess);
begin
  inherited Create(cChordPriority);
  FBase := ABase;
  FAccess := AAccess;
  FRound := TRound.Create;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
end;

destructor TAtlasIdeQuickChord.Destroy;
begin
  if FRound <> nil then
  begin
    FRound.Cancel;
  end;
  // Erst abmelden, dann freigeben (#493).
  if TAtlasKeyHook.Contains(Self) then
  begin
    TAtlasKeyHook.Remove(Self);
  end;
  FTimer.Free;
  inherited Destroy;
end;

function TAtlasIdeQuickChord.WantsKey(AKey: Word; AShift: TShiftState): Boolean;
begin
  // Im Hook gefragt, auch beim Loslassen: Die Taste des ersten Teils (Loslassen, Wiederholung) ist noch kein
  // zweiter Teil.
  Result := False;
  if not FWaiting or (AKey = FBaseKey) then
  begin
    Exit;
  end;
  case TAtlasQuickInput.Chord(TAtlasSettings.Current.QuickBookmarkChordWait,
    Integer(TThread.GetTickCount64 - FStarted), AKey) of
    TAtlasChordAction.PassOn:
      begin
        // Schlucken; HandleKey gibt die ganze Folge an die IDE.
        FWaiting := False;
        Result := True;
      end;
    TAtlasChordAction.Toggle:
      begin
        // Andere Taste: Lesezeichen, die Taste selbst läuft weiter in den Editor. Einzige Wirkung im Hook ist das
        // Ende des Wartens; Lesezeichen und Abmelden laufen nach der Nachrichtenverarbeitung.
        FWaiting := False;
        QueueFinish;
      end;
  end;
end;

procedure TAtlasIdeQuickChord.HandleKey(AKey: Word; AShift: TShiftState);
begin
  Finish;
  PassOn(AKey);
end;

procedure TAtlasIdeQuickChord.Tick(Sender: TObject);
var
  mElapsed: Integer;
begin
  try
    if not FWaiting then
    begin
      FTimer.Enabled := False;
      Exit;
    end;
    mElapsed := Integer(TThread.GetTickCount64 - FStarted);
    if TAtlasQuickInput.Chord(TAtlasSettings.Current.QuickBookmarkChordWait, mElapsed, 0) =
      TAtlasChordAction.Toggle then
    begin
      Finish;
      QueueToggle;
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.QuickBookmarks, E);
  end;
end;

procedure TAtlasIdeQuickChord.Finish;
begin
  FWaiting := False;
  FTimer.Enabled := False;
  if TAtlasKeyHook.Contains(Self) then
  begin
    TAtlasKeyHook.Remove(Self);
  end;
end;

procedure TAtlasIdeQuickChord.QueueFinish;
var
  mRound: IAtlasQuickChordRound;
begin
  mRound := FRound;
  TAtlasMainThread.ForceQueue(TAtlasFeature.QuickBookmarks,
    procedure
    begin
      if mRound.Valid then
      begin
        Finish;
        QueueToggle;
      end;
    end);
end;

procedure TAtlasIdeQuickChord.QueueToggle;
var
  mRound: IAtlasQuickChordRound;
begin
  mRound := FRound;
  TAtlasMainThread.ForceQueue(TAtlasFeature.QuickBookmarks,
    procedure
    begin
      if mRound.Valid then
      begin
        FAccess.QuickToggle;
      end;
    end);
end;

procedure TAtlasIdeQuickChord.PassOn(AKey: Word);
var
  mInputs: TArray<TInput>;
  mPressed: TArray<Word>;
  mModifier: Word;

  procedure Add(AVirtual: Word; AUp: Boolean);
  var
    mInput: TInput;
  begin
    mInput := Default(TInput);
    mInput.Itype := INPUT_KEYBOARD;
    mInput.ki.wVk := AVirtual;
    if AUp then
    begin
      mInput.ki.dwFlags := KEYEVENTF_KEYUP;
    end;
    mInputs := mInputs + [mInput];
  end;

begin
  mInputs := nil;
  // Umschalttasten des ersten Teils, die der Nutzer nicht mehr hält, kurz selbst drücken.
  mPressed := ReleasedModifiers(Word(TAtlasSettings.Current.QuickBookmarkKey));
  for mModifier in mPressed do
  begin
    Add(mModifier, False);
  end;
  Add(FBaseKey, False);
  Add(FBaseKey, True);
  for mModifier in mPressed do
  begin
    Add(mModifier, True);
  end;
  // Der zweite Teil mit den Umschalttasten, die der Nutzer gerade hält, wie er ihn gedrückt hat.
  Add(AKey, False);
  Add(AKey, True);
  FPassAt := TThread.GetTickCount64;
  if SendInput(Length(mInputs), mInputs[0], SizeOf(TInput)) <> Cardinal(Length(mInputs)) then
  begin
    FPassAt := 0;
    if Assigned(FBase.Message) then
    begin
      FBase.Message(TAtlasMarksViewTexts.Fmt(TAtlasMarksViewTextId.QuickBookmarkChordFailed, [Char(AKey)]));
    end;
  end;
end;

procedure TAtlasIdeQuickChord.Start;
begin
  FBaseKey := Word(TAtlasSettings.Current.QuickBookmarkKey) and $00FF;
  FStarted := TThread.GetTickCount64;
  FWaiting := True;
  if not TAtlasKeyHook.Contains(Self) then
  begin
    TAtlasKeyHook.Add(Self);
  end;
  FTimer.Enabled := True;
end;

function TAtlasIdeQuickChord.Pressed: Boolean;
var
  mWait: Integer;
begin
  // Der selbst gesendete erste Teil geht an die Faltung der IDE.
  if (FPassAt <> 0) and (TThread.GetTickCount64 - FPassAt < cPassMs) then
  begin
    FPassAt := 0;
    Exit(False);
  end;
  FPassAt := 0;
  Result := True;
  mWait := TAtlasSettings.Current.QuickBookmarkChordWait;
  if mWait <= 0 then
  begin
    QueueToggle;
    Exit;
  end;
  // Wiederholung der gehaltenen Taste, während Atlas noch wartet: weiter warten.
  if not FWaiting then
  begin
    Start;
  end;
end;

procedure TAtlasIdeQuickChord.Cancel;
begin
  FRound.Cancel;
  FRound := TRound.Create;
  Finish;
  FPassAt := 0;
end;

end.
