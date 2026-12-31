/// <summary>Definition und Referenzen einblenden in der IDE: Fenster unter der Zeile mit den Fundstellen.</summary>
/// <remarks>
/// Definition und Referenzen einblenden (#505) in der IDE:
/// - Alt+F12 (keys.peekDefinition): Deklaration am Cursor über
///   textDocument/declaration. Steht dort eine Routine, liefert die Gliederung
///   der Datei (documentSymbol) alle Überladungen; „Gehe zu Definition“ von
///   jeder Deklaration aus findet ihre Implementierung (TAtlasPeek.Pair).
/// - Umschalt+Alt+F12 (keys.peekReferences): Fundstellen aus
///   textDocument/references (#29), je Fundstelle ein Eintrag.
/// - Das Fenster (TAtlasPeekWindow) steht unter der Cursorzeile, so breit wie
///   der Editor, peek.heightLines Zeilen hoch; passt es nicht darunter, steht es
///   darüber. Farben, Schrift und Zoom wie der Editor (TAtlasIdeStyle).
/// - Tasten über den Tastatur-Hook, nur solange das Fenster offen ist: Escape
///   schließt (der Cursor bleibt), Enter öffnet die Stelle, Pfeile wechseln das
///   Ziel (bei nur einem scrollen sie), Bild auf/ab scrollt im Ausschnitt.
/// - Ein Zeitgeber schließt das Fenster, sobald sich Editor, Cursor oder
///   oberste Zeile ändern oder die IDE nicht mehr aktiv ist; so bleibt es beim
///   Weitertippen nicht stehen.
/// Dienste von Base (Symbol am Cursor, Sitzung, Meldungsansicht, aktueller Text einer Datei) reicht die Shell beim
/// Install als TAtlasPeekServices herein.
/// Nur im Hauptthread; die Anfragen gehen mit den Zeitgrenzen der Sitzung.</remarks>
unit Atlas.IDE.Base.Peek.Hosting.Commands;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Lsp.Session;

type
  /// <summary>Symbol am Cursor: Datei, Position und Name; False (mit Meldung) ohne Server oder Editor.</summary>
  TAtlasPeekSymbolAt = reference to function(out AFileName: string; out ALine, ACharacter: Integer;
    out AName: string): Boolean;

  /// <summary>Dienste von Base für das Einblenden; setzt die Shell.</summary>
  TAtlasPeekServices = record
    /// <summary>Symbol am Cursor; gleicht vorher alle offenen Puffer mit dem Server ab.</summary>
    SymbolAt: TAtlasPeekSymbolAt;
    /// <summary>Laufende Sitzung; nil ohne Server.</summary>
    Session: TFunc<TLspSession>;
    /// <summary>Zeile für die Meldungsansicht.</summary>
    Say: TProc<string>;
    /// <summary>Aktueller Text einer Datei: offener Puffer, offenes Formular, sonst die Platte.</summary>
    CurrentText: TFunc<string, string>;
  end;

  TAtlasIdePeek = class
  private class var
    FState: TObject;
  public
    /// <summary>Setzt die Dienste AServices und legt den Zustand an.</summary>
    class procedure Install(const AServices: TAtlasPeekServices); static;
    /// <summary>Schließt das Fenster, gibt den Zustand frei und vergisst die Dienste.</summary>
    class procedure Uninstall; static;
    /// <summary>Blendet die Definition am Cursor ein.</summary>
    class procedure PeekDefinition; static;
    /// <summary>Blendet die Referenzen am Cursor ein.</summary>
    class procedure PeekReferences; static;
    /// <summary>Schließt das Fenster, falls offen.</summary>
    class procedure Close; static;
  end;

implementation

uses
  Winapi.Windows,
  System.Types,
  System.Math,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Client,
  Atlas.IDE.Base.Peek.Hosting.Model,
  Atlas.IDE.Base.Peek.Hosting.Plan,
  Atlas.IDE.Base.Peek.Hosting.Strings,
  Atlas.Vcl.Popup.Window,
  Atlas.IDE.Base.Peek.Hosting.View,
  Atlas.ToolsApi.Keys.Hook,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Editor.Caret,
  Atlas.Text.Files,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Files.Contract;

const
  cWatchMs = 200;
  /// <summary>Nach Vervollständigung (0), Parameter-Hint (10) und Tooltip (20).</summary>
  cKeyPriority = 25;
  /// <summary>Höchstens so viele Referenzen in der Liste.</summary>
  cMaxReferences = 500;
  cSymbolTimeoutMs = 3000;

type
  TPeekState = class;

  TPeekKeys = class(TAtlasKeyClient)
  private
    FOwner: TPeekState;
  protected
    function WantsKey(AKey: Word; AShift: TShiftState): Boolean; override;
    procedure HandleKey(AKey: Word; AShift: TShiftState); override;
  public
    constructor Create(AOwner: TPeekState);
  end;

  TPeekState = class(TComponent)
  private
    FServices: TAtlasPeekServices;
    FWindow: TAtlasPeekWindow;
    FKeys: TPeekKeys;
    FTimer: TTimer;
    // Editor beim Öffnen: geändert = schließen.
    FShownView: Pointer;
    FShownCursor: TOTAEditPos;
    FShownTop: Integer;
    procedure Watch(Sender: TObject);
    procedure WindowOpen(Sender: TObject);
  public
    /// <summary>AServices gelten, bis Uninstall den Zustand freigibt.</summary>
    constructor Create(const AServices: TAtlasPeekServices); reintroduce;
    destructor Destroy; override;
    procedure Hide;
    procedure Open;
    procedure Show(AView: TAtlasPeekView);
  end;

function State: TPeekState;
begin
  Result := TPeekState(TAtlasIdePeek.FState);
end;

{ TPeekKeys }

constructor TPeekKeys.Create(AOwner: TPeekState);
begin
  inherited Create(cKeyPriority);
  FOwner := AOwner;
end;

function TPeekKeys.WantsKey(AKey: Word; AShift: TShiftState): Boolean;
begin
  Result := (FOwner.FWindow <> nil) and FOwner.FWindow.IsShown and (FOwner.FWindow.View <> nil) and
    (TAtlasPeekPlan.KeyOf(AKey, AShift, FOwner.FWindow.View.Count) <> TAtlasPeekKey.None);
end;

procedure TPeekKeys.HandleKey(AKey: Word; AShift: TShiftState);
var
  mView: TAtlasPeekView;
  mKey: TAtlasPeekKey;
begin
  try
    if (FOwner.FWindow = nil) or (FOwner.FWindow.View = nil) then
    begin
      Exit;
    end;
    mView := FOwner.FWindow.View;
    mKey := TAtlasPeekPlan.KeyOf(AKey, AShift, mView.Count);
    case mKey of
      TAtlasPeekKey.None:
        Exit;
      TAtlasPeekKey.Close:
        FOwner.Hide;
      TAtlasPeekKey.Open:
        FOwner.Open;
      TAtlasPeekKey.Previous:
        mView.SelectPrevious;
      TAtlasPeekKey.Next:
        mView.SelectNext;
      TAtlasPeekKey.ScrollUp:
        mView.ScrollBy(-1);
      TAtlasPeekKey.ScrollDown:
        mView.ScrollBy(1);
      TAtlasPeekKey.PageUp:
        mView.PageUp;
      TAtlasPeekKey.PageDown:
        mView.PageDown;
    end;
    if TAtlasPeekPlan.Stays(mKey) and (FOwner.FWindow.View <> nil) then
    begin
      FOwner.FWindow.ViewChanged;
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Peek, E);
  end;
end;

{ TPeekState }

constructor TPeekState.Create(const AServices: TAtlasPeekServices);
begin
  inherited Create(nil);
  FServices := AServices;
  FWindow := TAtlasPeekWindow.Create(Self);
  FWindow.GuardFeature := TAtlasFeature.Peek;
  FWindow.OnOpen := WindowOpen;
  FKeys := TPeekKeys.Create(Self);
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := cWatchMs;
  FTimer.OnTimer := Watch;
end;

destructor TPeekState.Destroy;
begin
  FTimer.Enabled := False;
  if TAtlasKeyHook.Contains(FKeys) then
  begin
    TAtlasKeyHook.Remove(FKeys);
  end;
  FKeys.Free;
  inherited Destroy;
end;

procedure TPeekState.Watch(Sender: TObject);
var
  mView: IOTAEditView;
  mStale: Boolean;
begin
  try
    if not FWindow.IsShown then
    begin
      Hide;
      Exit;
    end;
    mView := TAtlasEditorBuffer.TopView;
    // Weg, sobald sich Ansicht, Cursor oder Bildlauf ändern.
    mStale := not Application.Active or (mView = nil) or (Pointer(mView) <> FShownView);
    mStale := mStale or (mView.CursorPos.Line <> FShownCursor.Line) or (mView.CursorPos.Col <> FShownCursor.Col) or
      (mView.TopRow <> FShownTop);
    if mStale then
    begin
      Hide;
    end;
  except
    on E: Exception do
    begin
      Hide;
      TAtlasGuard.Report(TAtlasFeature.Peek, E);
    end;
  end;
end;

procedure TPeekState.WindowOpen(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Peek,
    procedure
    begin
      Open;
    end);
end;

procedure TPeekState.Hide;
begin
  FTimer.Enabled := False;
  if TAtlasKeyHook.Contains(FKeys) then
  begin
    TAtlasKeyHook.Remove(FKeys);
  end;
  FWindow.Dismiss;
end;

procedure TPeekState.Open;
var
  mPlace: TAtlasPeekPlace;
begin
  if (FWindow.View = nil) or (FWindow.View.Count = 0) then
  begin
    Exit;
  end;
  mPlace := FWindow.View.OpenPlace;
  Hide;
  if mPlace.FileName <> '' then
  begin
    TAtlasIdeNavigation.GoToLocation(mPlace.FileName, mPlace.Line, mPlace.Character);
  end;
end;

procedure TPeekState.Show(AView: TAtlasPeekView);
var
  mCaret, mEditor, mArea, mBounds: TRect;
  mEditorWindow: HWND;
  mView: IOTAEditView;
  mHeight: Integer;
begin
  mView := TAtlasEditorBuffer.TopView;
  if (mView = nil) or not TAtlasIdeCaret.TryFind(mEditorWindow, mCaret)
    or not GetWindowRect(mEditorWindow, mEditor) then
  begin
    AView.Free;
    Exit;
  end;
  TAtlasIdeStyle.Apply(FWindow, mCaret);
  mArea := TAtlasPopupWindow.WorkAreaAt(mCaret.CenterPoint);
  mHeight := FWindow.HeightForLines(TAtlasSettings.Current.PeekHeightLines);
  // Unter der Cursorzeile, sonst darüber; nie größer als der Platz.
  mBounds := TAtlasPeekPlan.Bounds(mCaret, mEditor, mArea, mHeight);
  FShownView := Pointer(mView);
  FShownCursor := mView.CursorPos;
  FShownTop := mView.TopRow;
  FWindow.ShowView(AView, mBounds);
  if not TAtlasKeyHook.Contains(FKeys) then
  begin
    TAtlasKeyHook.Add(FKeys);
  end;
  FTimer.Enabled := True;
end;

{ Ziele }

type
  /// <summary>Zeilen je Datei, einmal gelesen (offener Puffer, sonst Platte).</summary>
  TLineCache = class
  private
    FText: TFunc<string, string>;
    FLines: TDictionary<string, TArray<string>>;
  public
    /// <summary>AText liefert den aktuellen Text einer Datei.</summary>
    constructor Create(const AText: TFunc<string, string>);
    destructor Destroy; override;
    function Lines(const AFileName: string): TArray<string>;
  end;

{ TLineCache }

constructor TLineCache.Create(const AText: TFunc<string, string>);
begin
  inherited Create;
  FText := AText;
  FLines := TDictionary<string, TArray<string>>.Create;
end;

destructor TLineCache.Destroy;
begin
  FLines.Free;
  inherited Destroy;
end;

function TLineCache.Lines(const AFileName: string): TArray<string>;
var
  mKey, mText: string;
begin
  mKey := TPathKeys.KeyOf(AFileName);
  if FLines.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  try
    mText := FText(AFileName);
  except
    // Nicht lesbar: leerer Ausschnitt statt Fehler.
    on E: Exception do
    begin
      if not (TTextFiles.IsFileError(E) or (E is EAtlasTextFileError)) then
      begin
        raise;
      end;
      mText := '';
    end;
  end;
  Result := mText.Split([#13#10, #10]);
  FLines.Add(mKey, Result);
end;

function ToPlace(const ALocation: TLspLocation): TAtlasPeekPlace;
begin
  Result := TAtlasPeekPlace.Create(ALocation.FileName, ALocation.Line, ALocation.Character);
end;

function TabWidth: Integer;
const
  cDefaultTabWidth = 8;
var
  mView: IOTAEditView;
begin
  Result := cDefaultTabWidth;
  mView := TAtlasEditorBuffer.TopView;
  if (mView <> nil) and (mView.Buffer <> nil) then
  begin
    Result := TAtlasEditorBuffer.TabWidth(mView.Buffer);
  end;
end;

/// <summary>Überladungen an der Deklaration; ohne Antwort nur die Deklaration selbst.</summary>
function DeclarationPlaces(ASession: TLspSession; const ADeclaration: TAtlasPeekPlace): TArray<TAtlasPeekPlace>;
begin
  try
    Result := TAtlasPeek.Overloads(ASession.DocumentSymbols(ADeclaration.FileName, cSymbolTimeoutMs),
      ADeclaration.Line);
  except
    on ELspClientError do
      Result := nil;
  end;
  if Length(Result) = 0 then
  begin
    Result := [ADeclaration];
  end;
end;

/// <summary>Zu jeder Stelle die Implementierung über textDocument/definition.</summary>
function PairDefinitions(ASession: TLspSession; const APlaces: TArray<TAtlasPeekPlace>): TArray<TAtlasPeekTarget>;
begin
  Result := TAtlasPeek.Pair(APlaces,
    function(const APlace: TAtlasPeekPlace; out ATarget: TAtlasPeekPlace): Boolean
    var
      mFound: TArray<TLspLocation>;
    begin
      Result := False;
      try
        mFound := ASession.Definitions(APlace.FileName, APlace.Line, APlace.Character);
      except
        on ELspClientError do
          mFound := nil;
      end;
      if Length(mFound) > 0 then
      begin
        ATarget := ToPlace(mFound[0]);
        Result := True;
      end;
    end);
end;

function DefinitionEntries(ASession: TLspSession; const ADeclaration: TAtlasPeekPlace;
  const AText: TFunc<string, string>): TArray<TAtlasPeekEntry>;
var
  mTargets: TArray<TAtlasPeekTarget>;
  mCache: TLineCache;
  mIndex, mTabs: Integer;
  mLines, mBody: TArray<string>;
  mShow: Boolean;
begin
  mTargets := PairDefinitions(ASession, DeclarationPlaces(ASession, ADeclaration));
  mShow := TAtlasSettings.Current.PeekShowImplementation;
  mTabs := TabWidth;
  mCache := TLineCache.Create(AText);
  try
    SetLength(Result, Length(mTargets));
    for mIndex := 0 to High(mTargets) do
    begin
      mLines := mCache.Lines(mTargets[mIndex].Place.FileName);
      Result[mIndex].Target := mTargets[mIndex];
      if (mTargets[mIndex].Place.Line >= 0) and (mTargets[mIndex].Place.Line <= High(mLines)) then
      begin
        Result[mIndex].Excerpt := TAtlasPeek.Excerpt(mLines[mTargets[mIndex].Place.Line]);
      end;
      mBody := nil;
      if mTargets[mIndex].HasBody then
      begin
        mBody := mCache.Lines(mTargets[mIndex].Body.FileName);
      end;
      Result[mIndex].Rows := TAtlasPeek.DefinitionRows(mTargets[mIndex], mLines, mBody, mShow, mTabs);
    end;
  finally
    mCache.Free;
  end;
end;

function ReferenceEntries(const ALocations: TArray<TLspLocation>;
  const AText: TFunc<string, string>): TArray<TAtlasPeekEntry>;
var
  mCache: TLineCache;
  mIndex, mCount, mTabs: Integer;
  mLines: TArray<string>;
  mPlace: TAtlasPeekPlace;
begin
  Result := nil;
  mCount := Min(Length(ALocations), cMaxReferences);
  mTabs := TabWidth;
  mCache := TLineCache.Create(AText);
  try
    SetLength(Result, mCount);
    for mIndex := 0 to mCount - 1 do
    begin
      mPlace := ToPlace(ALocations[mIndex]);
      mLines := mCache.Lines(mPlace.FileName);
      Result[mIndex].Target.Place := mPlace;
      Result[mIndex].Target.HasBody := False;
      if (mPlace.Line >= 0) and (mPlace.Line <= High(mLines)) then
      begin
        Result[mIndex].Excerpt := TAtlasPeek.Excerpt(mLines[mPlace.Line]);
      end;
      // Erschlossene Treffer (#1119) wie im Ergebnisfenster mit ≈.
      if ALocations[mIndex].Confidence.Inferred then
      begin
        Result[mIndex].Excerpt := '≈ ' + Result[mIndex].Excerpt;
      end;
      Result[mIndex].Rows := TAtlasPeek.ReferenceRows(mPlace, mLines, mTabs);
    end;
  finally
    mCache.Free;
  end;
end;

type
  /// <summary>Bezeichner am Cursor: Datei, Name und Stelle (0-basiert).</summary>
  TPeekSpot = record
    FileName: string;
    Name: string;
    Line: Integer;
    Character: Integer;
  end;

/// <summary>Einträge und Titel für AMode; Ausnahme ELspClientError, wenn der Server nicht antwortet.</summary>
function PeekEntries(ACurrent: TLspSession; AMode: TAtlasPeekMode; const ASpot: TPeekSpot;
  const AText: TFunc<string, string>; out ATitle: string): TArray<TAtlasPeekEntry>;
var
  mFound: TArray<TLspLocation>;
begin
  Result := nil;
  if AMode = TAtlasPeekMode.Definition then
  begin
    mFound := ACurrent.Declarations(ASpot.FileName, ASpot.Line, ASpot.Character);
    if Length(mFound) > 0 then
    begin
      Result := DefinitionEntries(ACurrent, ToPlace(mFound[0]), AText);
    end;
    ATitle := TAtlasPeekStrings.Fmt(TAtlasPeekTextId.TitleDefinition, [ASpot.Name]);
  end
  else
  begin
    mFound := ACurrent.References(ASpot.FileName, ASpot.Line, ASpot.Character);
    Result := ReferenceEntries(mFound, AText);
    ATitle := TAtlasPeekStrings.Fmt(TAtlasPeekTextId.TitleReferences, [ASpot.Name, Length(mFound)]);
  end;
end;

procedure SayNothingFound(const ASay: TProc<string>; AMode: TAtlasPeekMode; const AName: string);
begin
  if AMode = TAtlasPeekMode.Definition then
  begin
    ASay(TAtlasPeekStrings.Fmt(TAtlasPeekTextId.NoDefinition, [AName]));
  end
  else
  begin
    ASay(TAtlasPeekStrings.Fmt(TAtlasPeekTextId.NoReferences, [AName]));
  end;
end;

procedure Run(AMode: TAtlasPeekMode);
var
  mOwner: TPeekState;
  mCurrent: TLspSession;
  mSpot: TPeekSpot;
  mTitle: string;
  mEntries: TArray<TAtlasPeekEntry>;
  mCursor: TCursor;
begin
  mOwner := State;
  if (mOwner = nil) or not TAtlasSettings.Current.Peek then
  begin
    Exit;
  end;
  mOwner.Hide;
  mCurrent := nil;
  if Assigned(mOwner.FServices.SymbolAt) and
    mOwner.FServices.SymbolAt(mSpot.FileName, mSpot.Line, mSpot.Character, mSpot.Name) then
  begin
    mCurrent := mOwner.FServices.Session();
  end;
  if mCurrent = nil then
  begin
    Exit;
  end;
  mCursor := Screen.Cursor;
  Screen.Cursor := crHourGlass;
  try
    try
      mEntries := PeekEntries(mCurrent, AMode, mSpot, mOwner.FServices.CurrentText, mTitle);
    except
      on E: ELspClientError do
      begin
        mOwner.FServices.Say(TAtlasPeekStrings.Fmt(TAtlasPeekTextId.Failed, [E.Message]));
        Exit;
      end;
    end;
  finally
    Screen.Cursor := mCursor;
  end;
  if Length(mEntries) = 0 then
  begin
    SayNothingFound(mOwner.FServices.Say, AMode, mSpot.Name);
  end
  else
  begin
    mOwner.Show(TAtlasPeekView.Create(mTitle, mEntries));
  end;
end;

{ TAtlasIdePeek }

class procedure TAtlasIdePeek.Install(const AServices: TAtlasPeekServices);
begin
  Uninstall;
  FState := TPeekState.Create(AServices);
end;

class procedure TAtlasIdePeek.Uninstall;
var
  mOwner: TPeekState;
begin
  mOwner := State;
  FState := nil;
  if mOwner = nil then
  begin
    Exit;
  end;
  mOwner.Hide;
  mOwner.Free;
end;

class procedure TAtlasIdePeek.PeekDefinition;
begin
  Run(TAtlasPeekMode.Definition);
end;

class procedure TAtlasIdePeek.PeekReferences;
begin
  Run(TAtlasPeekMode.References);
end;

class procedure TAtlasIdePeek.Close;
begin
  if State <> nil then
  begin
    State.Hide;
  end;
end;

end.
