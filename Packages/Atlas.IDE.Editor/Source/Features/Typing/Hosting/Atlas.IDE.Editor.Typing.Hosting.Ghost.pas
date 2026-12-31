/// <summary>Schattentext-Vorschläge nach Enter im Editor (#1890): Anzeige, Tasten und Puffer für alle
/// Anbieter.</summary>
/// <remarks>
/// Anbieter kommen aus Atlas.IDE.Base.Foundation.GhostSuggestions; schlagen mehrere etwas vor, gewinnt der zuerst
/// angemeldete (Reihenfolge: Atlas.IDE.Editor.Typing.Composition.Ghost).
/// - Auslöser ist Atlas.IDE.Editor.Typing.Hosting.EnterWatch nach „Muster fortsetzen“ (#671):
///   Zeigt das Muster einen Vorschlag, fragt Atlas hier nicht. Der Handler
///   übernimmt die Zeile nie.
/// - Nach der Tipp-Pause (suggestions.delayMs) fragt Atlas die Anbieter, wenn
///   die Schreibmarke noch am Ende der leeren Zeile steht und die Zeile darüber
///   unverändert ist; die Arbeit läuft im Hintergrund (TAtlasBackgroundRequest).
///   Hat sich bis zur Antwort etwas geändert, verfällt sie.
/// - Anzeige wie beim Muster über die Vorschau aus Base (IAtlasEditorPreview, Element PatternPreview):
///   eine Zeile, der Block in einer Zeile (IAtlasGhostText). Im Statusfeld
///   steht der Text des Anbieters („gelernt aus N Stellen“) mit den Belegen
///   im Hinweis, soweit er welche nennt; ein Klick springt hin.
/// - Tab schreibt den Rest als einen Rückgängig-Schritt, Strg+→ das nächste
///   Wort, Esc verwirft (der Anbieter zählt es). Ist alles geschrieben, steht
///   die Schreibmarke im Rumpf. Jede andere Änderung und jeder Wechsel der
///   Ansicht verwirft den Vorschlag.
/// - Meldet sich ein Anbieter ab (Modul entladen, #1922), verfällt sein
///   Vorschlag, und eine laufende Anfrage wird abgewartet. Die Arbeit der
///   Anbieter löst der Hintergrund-Thread selbst; danach kennt Base die Anbieter
///   der Anfrage nur noch als Zeiger und fragt die Liste, ob es sie noch gibt.
/// - Tasten, Schattentext und Prüfungen rechnet IAtlasGhostRules; die Anbieter
///   erreicht der Editorteil nur über TAtlasGhostProviderAccess.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Typing.Hosting.Ghost;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.ExtCtrls,
  Vcl.Menus,
  ToolsAPI,
  Atlas.Plugin.Lsp.BackgroundRequest,
  Atlas.IDE.Editor.Typing.Contract.Ghost,
  Atlas.IDE.Editor.Typing.Contract.GhostProviders,
  Atlas.IDE.Base.Foundation.GhostSuggestions,
  Atlas.ToolsApi.Keys.Hook,
  Atlas.IDE.Base.Foundation.EditorPreview;

type
  /// <summary>Feld im Statusfeld setzen; leerer Text entfernt es.</summary>
  TAtlasGhostStatus = reference to procedure(const AText, AHint: string; const AOnClick: TProc<TPoint>);

  TAtlasIdeGhostSuggestions = class
  private const
    /// <summary>Wie beim Muster fortsetzen: nach der Vervollständigung, vor Parameterhilfe und Platzhaltern.
    /// </summary>
    cKeyPriority = 6;
  private type
    TKeys = class(TAtlasKeyClient)
    protected
      function WantsKey(AKey: Word; AShift: TShiftState): Boolean; override;
      procedure HandleKey(AKey: Word; AShift: TShiftState); override;
    end;
    /// <summary>Ereignisse von Zeitgeber und Menü.</summary>
    TEvents = class
      /// <summary>Wartezeit nach Enter abgelaufen: Anbieter fragen.</summary>
      procedure Tick(Sender: TObject);
      /// <summary>Menüeintrag einer Fundstelle: dorthin springen.</summary>
      procedure LocationClick(Sender: TObject);
    end;
    /// <summary>Stand nach Enter bzw. beim Fragen.</summary>
    TAsked = record
      FileName: string;
      /// <summary>Leere Zeile, 0-basiert.</summary>
      Line: Integer;
      LineText: string;
      PreviousText: string;
    end;
    /// <summary>Sichtbarer Vorschlag: Datei, Schreibmarke (1-basiert), Anbieter, Vorschlag, Rest.</summary>
    TShown = record
      FileName: string;
      Line: Integer;
      Column: Integer;
      /// <summary>Erste Zeile des Blocks (1-basiert); Finish setzt die Schreibmarke nur innerhalb des Blocks.
      /// </summary>
      BlockLine: Integer;
      Provider: IAtlasGhostProvider;
      Proposal: TAtlasGhostProposal;
      Ghost: IAtlasGhostText;
      /// <summary>So viele Zeichen vor der Schreibmarke ersetzt das erste Schreiben (tiefer eingerückte Zeile).
      /// </summary>
      Replace: Integer;
    end;
  private class var
    FBusy: TFunc<Boolean>;
    FStatus: TAtlasGhostStatus;
    FProviders: TAtlasGhostProviderAccess;
    FRules: IAtlasGhostRules;
    FPreview: IAtlasEditorPreview;
    FKeys: TKeys;
    FEvents: TEvents;
    FTimer: TTimer;
    FMenu: TPopupMenu;
    FRequest: TAtlasBackgroundRequest;
    FPending: TAsked;
    /// <summary>Sichtbarer Vorschlag; leerer Dateiname: keiner.</summary>
    FShown: TShown;
    /// <summary>Eigenes Schreiben: die folgende Änderung verwirft den Vorschlag nicht.</summary>
    FOwnWrite: Boolean;
    /// <summary>Handler nach Enter: merkt die neue Zeile und fragt nach der eingestellten Wartezeit.</summary>
    class function Run(const AView: IOTAEditView): Boolean; static;
    /// <summary>Stand von AView für die leere Zeile ALine (0-basiert) und die Zeile darüber.</summary>
    class function AskedOf(const AView: IOTAEditView; ALine: Integer): TAsked; static;
    /// <summary>Steht die Schreibmarke von AView noch am Ende der leeren Zeile aus AAsked, Zeile darüber gleich?
    /// </summary>
    class function StillAt(const AView: IOTAEditView; const AAsked: TAsked; ACompareLine: Boolean): Boolean;
      static;
    /// <summary>Darf in AView nach Enter gefragt werden (Quelltext, schreibbar, Atlas tippt nicht gerade)?
    /// </summary>
    class function CanAsk(const AView: IOTAEditView): Boolean; static;
    /// <summary>Kontext für die Anbieter: Datei, Zeile, ganzer Text und Einrückweite.</summary>
    class function ContextOf(const AView: IOTAEditView; const AAsked: TAsked): TAtlasGhostContext; static;
    /// <summary>Fragt die eingeschalteten Anbieter, wenn die Schreibmarke noch in der Zeile nach Enter steht.</summary>
    class procedure Ask; static;
    /// <summary>Fragt die Anbieter nacheinander im Hintergrund; der erste Vorschlag gewinnt.</summary>
    class procedure Start(const AAsked: TAsked; const AWorks: TArray<TAtlasGhostWork>;
      const AProviders: TArray<IAtlasGhostProvider>); static;
    /// <summary>Vorschlag von AProvider auf AAsked zeigen, wenn die Schreibmarke noch dort steht und nichts anderes
    /// offen ist.</summary>
    class procedure Answered(const AAsked: TAsked; const AProvider: IAtlasGhostProvider;
      const AProposal: TAtlasGhostProposal); static;
    /// <summary>Rest des Vorschlags als Vorschau an der Schreibmarke zeigen.</summary>
    class procedure ShowGhost; static;
    /// <summary>Steht die Schreibmarke an der Stelle des Vorschlags?</summary>
    class function AtSuggestion: Boolean; static;
    /// <summary>Schreibt AText an der Schreibmarke als einen Rückgängig-Schritt.</summary>
    class procedure WriteAtCursor(const AText: string); static;
    /// <summary>Vorschlag ganz geschrieben: verwerfen, Schreibmarke an die Zielstelle, Übernahme an den Anbieter
    /// melden.</summary>
    class procedure Finish; static;
    /// <summary>Feld im Statusfeld leeren.</summary>
    class procedure ClearStatus; static;
    /// <summary>Klick aufs Statusfeld: Menü mit den Fundstellen des Vorschlags an APoint.</summary>
    class procedure StatusClick(APoint: TPoint); static;
  public
    /// <summary>Meldet den Handler nach Enter an. ABusy: Vervollständigung oder Platzhalter offen; AStatus: Feld im
    /// Statusfeld; AProviders: Zugang zu den Anbietern; ARules rechnet Tasten und Schattentext; APreview zeigt den
    /// Vorschlag (nil: nichts zu sehen).</summary>
    class procedure Install(const ABusy: TFunc<Boolean>; const AStatus: TAtlasGhostStatus;
      const AProviders: TAtlasGhostProviderAccess; const ARules: IAtlasGhostRules;
      const APreview: IAtlasEditorPreview); static;
    /// <summary>Meldet Handler und Tasten ab, verwirft den Vorschlag und wartet die laufende Anfrage ab.</summary>
    class procedure Uninstall; static;
    /// <summary>Eingeschaltet, mit Regeln und mindestens einem eingeschalteten Anbieter?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Steht gerade ein Vorschlag?</summary>
    class function Visible: Boolean; static;
    /// <summary>Vorschlag verwerfen, ohne den Anbieter zu benachrichtigen; die wartende Frage entfällt.</summary>
    class procedure Dismiss; static;
    /// <summary>Aus EditorViewModified: eine fremde Änderung verwirft einen sichtbaren Vorschlag.</summary>
    class procedure EditorModified; static;
    /// <summary>Tab: den ganzen Rest schreiben.</summary>
    class procedure AcceptAll; static;
    /// <summary>Strg+→: das nächste Wort schreiben.</summary>
    class procedure AcceptWord; static;
    /// <summary>Esc: verwerfen und dem Anbieter melden.</summary>
    class procedure Reject; static;
  end;

implementation

uses
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Editor.Typing.Hosting.EnterWatch;

const
  cHandlerName = 'GhostSuggestions';

{ TAtlasIdeGhostSuggestions.TKeys }

function TAtlasIdeGhostSuggestions.TKeys.WantsKey(AKey: Word; AShift: TShiftState): Boolean;
begin
  Result := Visible and (FRules <> nil) and AtSuggestion and (FRules.KeyOf(AKey, AShift) <> TAtlasGhostKey.None);
end;

procedure TAtlasIdeGhostSuggestions.TKeys.HandleKey(AKey: Word; AShift: TShiftState);
var
  mKey: TAtlasGhostKey;
begin
  mKey := TAtlasGhostKey.None;
  if FRules <> nil then
  begin
    mKey := FRules.KeyOf(AKey, AShift);
  end;
  TAtlasGuard.Run(TAtlasFeature.LearnedSuggestions,
    procedure
    begin
      case mKey of
        TAtlasGhostKey.AcceptAll:
          AcceptAll;
        TAtlasGhostKey.AcceptWord:
          AcceptWord;
      else
        Reject;
      end;
    end);
end;

{ TAtlasIdeGhostSuggestions.TEvents }

procedure TAtlasIdeGhostSuggestions.TEvents.Tick(Sender: TObject);
begin
  FTimer.Enabled := False;
  TAtlasGuard.Run(TAtlasFeature.LearnedSuggestions, Ask);
end;

procedure TAtlasIdeGhostSuggestions.TEvents.LocationClick(Sender: TObject);
var
  mIndex: Integer;
  mLocations: TArray<TAtlasGhostLocation>;
begin
  mIndex := (Sender as TMenuItem).Tag;
  mLocations := FShown.Proposal.Locations;
  if (mIndex >= 0) and (mIndex <= High(mLocations)) then
  begin
    TAtlasGuard.Run(TAtlasFeature.LearnedSuggestions,
      procedure
      begin
        TAtlasIdeNavigation.GoToLocation(mLocations[mIndex].FileName, mLocations[mIndex].Line, 0);
      end);
  end;
end;

{ TAtlasIdeGhostSuggestions }

class function TAtlasIdeGhostSuggestions.Run(const AView: IOTAEditView): Boolean;
begin
  Result := False;
  Dismiss;
  if (FTimer = nil) or not CanAsk(AView) then
  begin
    Exit;
  end;
  FPending := AskedOf(AView, AView.CursorPos.Line - 1);
  // Eine Zeile "/befehl" darüber gehört den Schnellbefehlen (#293).
  if not FRules.Applies(FPending.PreviousText) or (Trim(FPending.PreviousText) = '') then
  begin
    FPending := Default(TAsked);
    Exit;
  end;
  FTimer.Interval := TAtlasEditorSettings.Current.SuggestionsDelayMs;
  FTimer.Enabled := True;
end;

class function TAtlasIdeGhostSuggestions.AskedOf(const AView: IOTAEditView; ALine: Integer): TAsked;
begin
  Result.FileName := AView.Buffer.FileName;
  Result.Line := ALine;
  Result.LineText := TAtlasEditorBuffer.LineText(AView, ALine + 1);
  Result.PreviousText := TAtlasEditorBuffer.LineText(AView, ALine);
end;

class function TAtlasIdeGhostSuggestions.StillAt(const AView: IOTAEditView; const AAsked: TAsked;
  ACompareLine: Boolean): Boolean;
var
  mNow: TAsked;
  mCursor: TOTAEditPos;
begin
  Result := (AAsked.FileName <> '') and (AView <> nil) and (AView.Buffer <> nil) and
    (AView = TAtlasEditorBuffer.ActiveView) and TPathKeys.Same(AView.Buffer.FileName, AAsked.FileName) and
    not AView.Buffer.IsReadOnly;
  if not Result then
  begin
    Exit;
  end;
  mCursor := AView.CursorPos;
  mNow := AskedOf(AView, AAsked.Line);
  Result := (mCursor.Line - 1 = AAsked.Line) and (Trim(mNow.LineText) = '') and
    (mNow.PreviousText = AAsked.PreviousText) and
    (TLspSession.ColumnToIndex(mNow.LineText, mCursor.Col, TAtlasEditorBuffer.TabWidth(AView.Buffer)) =
    Length(mNow.LineText));
  if Result and ACompareLine then
  begin
    Result := mNow.LineText = AAsked.LineText;
  end;
end;

class function TAtlasIdeGhostSuggestions.CanAsk(const AView: IOTAEditView): Boolean;
begin
  Result := (FRules <> nil) and (AView <> nil) and (AView.Buffer <> nil) and not AView.Buffer.IsReadOnly and
    FRules.IsSource(AView.Buffer.FileName);
  if Result and Assigned(FBusy) then
  begin
    Result := not FBusy();
  end;
end;

class function TAtlasIdeGhostSuggestions.ContextOf(const AView: IOTAEditView; const AAsked: TAsked):
  TAtlasGhostContext;
begin
  Result.FileName := AAsked.FileName;
  Result.Line := AAsked.Line;
  Result.Text := TAtlasEditorBuffer.Text(AView.Buffer);
  Result.TabSize := TAtlasEditorBuffer.BlockIndent(AView.Buffer);
  Result.InsertSpaces := True;
end;

class procedure TAtlasIdeGhostSuggestions.Ask;
var
  mView: IOTAEditView;
  mAsked: TAsked;
  mContext: TAtlasGhostContext;
  mProvider: IAtlasGhostProvider;
  mWork: TAtlasGhostWork;
  mWorks: TArray<TAtlasGhostWork>;
  mProviders, mAll: TArray<IAtlasGhostProvider>;
  mCount: Integer;
begin
  mAsked := FPending;
  FPending := Default(TAsked);
  mView := TAtlasEditorBuffer.ActiveView;
  if (FRequest = nil) or FRequest.Busy or not CanAsk(mView) or not StillAt(mView, mAsked, False) then
  begin
    Exit;
  end;
  // Stand beim Fragen: Die Einrückung beim Tippen kann die Zeile nach Enter noch geändert haben.
  mAsked := AskedOf(mView, mAsked.Line);
  mContext := ContextOf(mView, mAsked);
  mAll := nil;
  if Assigned(FProviders.List) then
  begin
    mAll := FProviders.List();
  end;
  SetLength(mWorks, Length(mAll));
  SetLength(mProviders, Length(mAll));
  mCount := 0;
  for mProvider in mAll do
  begin
    if not mProvider.Enabled then
    begin
      Continue;
    end;
    mWork := mProvider.Prepare(mContext);
    if Assigned(mWork) then
    begin
      // Zuweisen statt mWorks + [mWork]: Delphi ruft die Methodenreferenz im Array-Literal auf (E2035).
      mWorks[mCount] := mWork;
      mProviders[mCount] := mProvider;
      Inc(mCount);
    end;
  end;
  SetLength(mWorks, mCount);
  SetLength(mProviders, mCount);
  if mCount > 0 then
  begin
    Start(mAsked, mWorks, mProviders);
  end;
end;

class procedure TAtlasIdeGhostSuggestions.Start(const AAsked: TAsked; const AWorks: TArray<TAtlasGhostWork>;
  const AProviders: TArray<IAtlasGhostProvider>);
var
  mAsked: TAsked;
  mWorks: TArray<TAtlasGhostWork>;
  mKeys: TArray<Pointer>;
  mFound: Integer;
  mIndex: Integer;
  mProposal: TAtlasGhostProposal;
begin
  // Kopien: Anonyme Methoden fangen keine const-Parameter ein.
  mAsked := AAsked;
  mWorks := AWorks;
  // Nur Zeiger: Ein Verweis hielte den Anbieter eines entladenen Moduls bis zum Abschluss fest.
  SetLength(mKeys, Length(AProviders));
  for mIndex := 0 to High(AProviders) do
  begin
    mKeys[mIndex] := Pointer(AProviders[mIndex]);
  end;
  mFound := -1;
  mProposal := Default(TAtlasGhostProposal);
  FRequest.Start(
    procedure
    var
      mWork: Integer;
    begin
      try
        for mWork := 0 to High(mWorks) do
        begin
          if mWorks[mWork](mProposal) then
          begin
            mFound := mWork;
            Exit;
          end;
        end;
      finally
        // Die Arbeit gehört dem Anbieter: hier lösen, nicht erst mit dem Abschluss im Hauptthread
        // (ProviderRemoving wartet nur auf diesen Thread).
        mWorks := nil;
      end;
    end,
    procedure(AOk: Boolean; const AError: string)
    var
      mProvider: IAtlasGhostProvider;
    begin
      if not AOk or (mFound < 0) then
      begin
        Exit;
      end;
      mProvider := nil;
      if Assigned(FProviders.Find) then
      begin
        mProvider := FProviders.Find(mKeys[mFound]);
      end;
      if mProvider <> nil then
      begin
        Answered(mAsked, mProvider, mProposal);
      end;
    end);
end;

class procedure TAtlasIdeGhostSuggestions.Answered(const AAsked: TAsked; const AProvider: IAtlasGhostProvider;
  const AProposal: TAtlasGhostProposal);
var
  mView: IOTAEditView;
  mBlock, mLineBreak, mText: string;
  mWritten: Integer;
begin
  mView := TAtlasEditorBuffer.ActiveView;
  if Visible or (Length(AProposal.Lines) = 0) or not StillAt(mView, AAsked, True) or
    (Assigned(FBusy) and FBusy()) then
  begin
    Exit;
  end;
  mText := TAtlasEditorBuffer.Text(mView.Buffer);
  mLineBreak := TTextLines.LineBreakOf(mText);
  mBlock := string.Join(mLineBreak, AProposal.Lines);
  mWritten := FRules.Written(mBlock, AAsked.LineText);
  FShown.Replace := 0;
  if mWritten = 0 then
  begin
    FShown.Replace := Length(AAsked.LineText);
  end;
  FShown.Ghost := FRules.NewText(mBlock, mWritten);
  if FShown.Ghost.Finished then
  begin
    Exit;
  end;
  FShown.FileName := AAsked.FileName;
  FShown.Line := mView.CursorPos.Line;
  FShown.Column := mView.CursorPos.Col;
  FShown.BlockLine := FShown.Line;
  FShown.Provider := AProvider;
  FShown.Proposal := AProposal;
  TAtlasKeyHook.Add(FKeys);
  ShowGhost;
  if Assigned(FStatus) then
  begin
    FStatus(AProposal.StatusText, AProposal.Hint,
      procedure(APoint: TPoint)
      begin
        StatusClick(APoint);
      end);
  end;
end;

class procedure TAtlasIdeGhostSuggestions.ShowGhost;
begin
  if FPreview = nil then
  begin
    Exit;
  end;
  FPreview.Show(FShown.FileName, FShown.Line, FShown.Column, FShown.Ghost.Display);
end;

class function TAtlasIdeGhostSuggestions.AtSuggestion: Boolean;
begin
  Result := TAtlasEditorBuffer.CursorAt(FShown.FileName, FShown.Line, FShown.Column);
end;

class procedure TAtlasIdeGhostSuggestions.WriteAtCursor(const AText: string);
var
  mView: IOTAEditView;
  mBuffer: IOTAEditBuffer;
  mText, mLineText: string;
  mLine, mCharacter, mTabWidth, mStart: Integer;
  mLines: TArray<string>;
  mTarget: TOTAEditPos;
begin
  mView := TAtlasEditorBuffer.ActiveView;
  mBuffer := mView.Buffer;
  mText := TAtlasEditorBuffer.Text(mBuffer);
  mTabWidth := TAtlasEditorBuffer.TabWidth(mBuffer);
  mLine := FShown.Line - 1;
  mLineText := TAtlasEditorBuffer.LineText(mView, FShown.Line);
  mCharacter := TLspSession.ColumnToIndex(mLineText, FShown.Column, mTabWidth);
  FOwnWrite := True;
  mStart := TAtlasEditorBuffer.CharOffset(mText, mLine, mCharacter - FShown.Replace);
  TAtlasEditorSnapshots.ReplaceText(mBuffer, mText, mStart,
    TAtlasEditorBuffer.CharOffset(mText, mLine, mCharacter) - mStart, AText);
  // Schreibmarke ans Ende des Geschriebenen.
  mLines := AText.Split([#13#10, #10]);
  mCharacter := mCharacter - FShown.Replace;
  FShown.Replace := 0;
  if Length(mLines) > 1 then
  begin
    Inc(mLine, High(mLines));
    mCharacter := Length(mLines[High(mLines)]);
  end
  else
  begin
    Inc(mCharacter, Length(AText));
  end;
  mTarget.Line := mLine + 1;
  mTarget.Col := TLspSession.IndexToColumn(TAtlasEditorBuffer.LineText(mView, mTarget.Line), mCharacter, mTabWidth);
  mView.CursorPos := mTarget;
  mView.MoveViewToCursor;
  FShown.Line := mTarget.Line;
  FShown.Column := mTarget.Col;
  // Die Änderung kommt über EditorViewModified, danach gilt jede Änderung wieder als fremd.
  TAtlasMainThread.ForceQueue(TAtlasFeature.LearnedSuggestions,
    procedure
    begin
      FOwnWrite := False;
    end);
end;

class procedure TAtlasIdeGhostSuggestions.Finish;
var
  mView: IOTAEditView;
  mTarget: TOTAEditPos;
  mProvider: IAtlasGhostProvider;
  mProposal: TAtlasGhostProposal;
  mBlockLine: Integer;
begin
  mProvider := FShown.Provider;
  mProposal := FShown.Proposal;
  mBlockLine := FShown.BlockLine;
  Dismiss;
  mView := TAtlasEditorBuffer.ActiveView;
  // Zielzeile außerhalb des eingefügten Blocks (Anbieter liefert sie falsch): Die Schreibmarke bleibt am Ende
  // des Geschriebenen, statt an den Anfang der Unit zu springen.
  if (mView <> nil) and (mProposal.CursorLine + 1 >= mBlockLine) and
    (mProposal.CursorLine + 1 < mBlockLine + Length(mProposal.Lines)) then
  begin
    mTarget.Line := mProposal.CursorLine + 1;
    mTarget.Col := TLspSession.IndexToColumn(TAtlasEditorBuffer.LineText(mView, mTarget.Line),
      mProposal.CursorCharacter, TAtlasEditorBuffer.TabWidth(mView.Buffer));
    mView.CursorPos := mTarget;
    mView.MoveViewToCursor;
    mView.Paint;
  end;
  if mProvider <> nil then
  begin
    mProvider.Accepted(mProposal);
  end;
end;

class procedure TAtlasIdeGhostSuggestions.ClearStatus;
begin
  if Assigned(FStatus) then
  begin
    FStatus('', '', nil);
  end;
end;

class procedure TAtlasIdeGhostSuggestions.StatusClick(APoint: TPoint);
var
  mIndex: Integer;
  mItem: TMenuItem;
begin
  if not Visible or (FRules = nil) or (Length(FShown.Proposal.Locations) = 0) then
  begin
    Exit;
  end;
  FreeAndNil(FMenu);
  FMenu := TPopupMenu.Create(nil);
  for mIndex := 0 to High(FShown.Proposal.Locations) do
  begin
    mItem := TMenuItem.Create(FMenu);
    mItem.Caption := FRules.EvidenceText(FShown.Proposal.Locations[mIndex].FileName,
      FShown.Proposal.Locations[mIndex].Line);
    mItem.Tag := mIndex;
    mItem.OnClick := FEvents.LocationClick;
    FMenu.Items.Add(mItem);
  end;
  FMenu.Popup(APoint.X, APoint.Y);
end;

/// <summary>AProvider meldet sich ab: sein Vorschlag weg, eine laufende Anfrage abwarten.</summary>
procedure ProviderRemoving(const AProvider: IAtlasGhostProvider);
begin
  if TAtlasIdeGhostSuggestions.FShown.Provider = AProvider then
  begin
    TAtlasIdeGhostSuggestions.Dismiss;
  end;
  if (TAtlasIdeGhostSuggestions.FRequest <> nil) and TAtlasIdeGhostSuggestions.FRequest.Busy then
  begin
    // Der Destruktor wartet den Thread ab und verwirft den Abschluss; danach eine neue Anfrage.
    FreeAndNil(TAtlasIdeGhostSuggestions.FRequest);
    TAtlasIdeGhostSuggestions.FRequest := TAtlasBackgroundRequest.Create(TAtlasFeature.LearnedSuggestions);
  end;
end;

class procedure TAtlasIdeGhostSuggestions.Install(const ABusy: TFunc<Boolean>; const AStatus: TAtlasGhostStatus;
  const AProviders: TAtlasGhostProviderAccess; const ARules: IAtlasGhostRules; const APreview: IAtlasEditorPreview);
begin
  FBusy := ABusy;
  FStatus := AStatus;
  FProviders := AProviders;
  FRules := ARules;
  FPreview := APreview;
  if FKeys = nil then
  begin
    FKeys := TKeys.Create(cKeyPriority);
  end;
  if FEvents = nil then
  begin
    FEvents := TEvents.Create;
  end;
  if FTimer = nil then
  begin
    FTimer := TTimer.Create(nil);
    FTimer.Enabled := False;
    FTimer.OnTimer := FEvents.Tick;
  end;
  if FRequest = nil then
  begin
    FRequest := TAtlasBackgroundRequest.Create(TAtlasFeature.LearnedSuggestions);
  end;
  if Assigned(FProviders.Watch) then
  begin
    FProviders.Watch(
      procedure(const AProvider: IAtlasGhostProvider)
      begin
        ProviderRemoving(AProvider);
      end);
  end;
  TAtlasEnterWatch.Add(cHandlerName,
    function: Boolean
    begin
      Result := Enabled;
    end,
    function(const AView: IOTAEditView): Boolean
    begin
      Result := Run(AView);
    end);
end;

class procedure TAtlasIdeGhostSuggestions.Uninstall;
begin
  TAtlasEnterWatch.Remove(cHandlerName);
  if Assigned(FProviders.Watch) then
  begin
    FProviders.Watch(nil);
  end;
  Dismiss;
  if FKeys <> nil then
  begin
    TAtlasKeyHook.Remove(FKeys);
  end;
  // Wartet die laufende Anfrage ab und verwirft ihre Antwort.
  FreeAndNil(FRequest);
  FreeAndNil(FTimer);
  FreeAndNil(FMenu);
  FreeAndNil(FEvents);
  FreeAndNil(FKeys);
  FPreview := nil;
  FBusy := nil;
  FStatus := nil;
  FProviders := Default(TAtlasGhostProviderAccess);
  FRules := nil;
end;

class function TAtlasIdeGhostSuggestions.Enabled: Boolean;
begin
  Result := (FRules <> nil) and Assigned(FProviders.AnyEnabled) and TAtlasEditorSettings.Current.Enabled and
    FProviders.AnyEnabled();
end;

class function TAtlasIdeGhostSuggestions.Visible: Boolean;
begin
  Result := FShown.FileName <> '';
end;

class procedure TAtlasIdeGhostSuggestions.Dismiss;
begin
  if FTimer <> nil then
  begin
    FTimer.Enabled := False;
  end;
  FPending := Default(TAsked);
  if FShown.FileName = '' then
  begin
    Exit;
  end;
  FShown.FileName := '';
  FShown.Provider := nil;
  FShown.Proposal := Default(TAtlasGhostProposal);
  FShown.Ghost := nil;
  FOwnWrite := False;
  if FKeys <> nil then
  begin
    TAtlasKeyHook.Remove(FKeys);
  end;
  if FPreview <> nil then
  begin
    FPreview.Clear;
  end;
  ClearStatus;
end;

class procedure TAtlasIdeGhostSuggestions.EditorModified;
begin
  if Visible and FOwnWrite and AtSuggestion then
  begin
    Exit;
  end;
  // Die wartende Frage prüft beim Ablauf selbst, ob die Zeile noch leer ist (die Einrückung beim Tippen darf sie
  // noch ändern); nur ein sichtbarer Vorschlag verschwindet.
  if Visible then
  begin
    Dismiss;
  end;
end;

class procedure TAtlasIdeGhostSuggestions.AcceptAll;
begin
  if not Visible or not AtSuggestion then
  begin
    Dismiss;
    Exit;
  end;
  WriteAtCursor(FShown.Ghost.Rest);
  Finish;
end;

class procedure TAtlasIdeGhostSuggestions.AcceptWord;
var
  mWord: string;
begin
  if not Visible or not AtSuggestion then
  begin
    Dismiss;
    Exit;
  end;
  mWord := FShown.Ghost.NextWord;
  WriteAtCursor(mWord);
  FShown.Ghost.Advance(mWord);
  if FShown.Ghost.Finished then
  begin
    Finish;
    Exit;
  end;
  ShowGhost;
  TAtlasEditorBuffer.ActiveView.Paint;
end;

class procedure TAtlasIdeGhostSuggestions.Reject;
var
  mProvider: IAtlasGhostProvider;
  mProposal: TAtlasGhostProposal;
begin
  mProvider := FShown.Provider;
  mProposal := FShown.Proposal;
  Dismiss;
  if mProvider <> nil then
  begin
    mProvider.Rejected(mProposal);
  end;
end;

end.
