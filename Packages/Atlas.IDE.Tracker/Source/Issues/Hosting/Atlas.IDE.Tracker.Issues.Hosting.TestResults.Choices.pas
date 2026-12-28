/// <summary>Entscheidungen der Kachel „Testergebnisse“ ohne Fenster: Raster, Trefferflächen, Knöpfe, Klicks und
/// Kontextmenü.</summary>
/// <remarks>Die Kachel (Hosting.TestResults) zeichnet nach dem Raster, fragt hier, was ein Klick bedeutet, und führt
/// ihn später im Hauptthread aus (#4382).</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.TestResults.Choices;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.TestResults,
  Atlas.IDE.Tracker.Issues.Contract.TestResultsView,
  Atlas.IDE.Tracker.Issues.Hosting.TestResults.Text;

type
{$SCOPEDENUMS ON}
  /// <summary>Was an einer Stelle der Kachel liegt.</summary>
  TAtlasTestResultsHitKind = (None, Row, Failure, Rerun, Debug, Browse, More, Slow, Compare);
  /// <summary>Was die Kachel nach einem Klick tut; Choose wählt nur den Fehlschlag.</summary>
  TAtlasTestResultsActionKind = (None, Choose, Select, OpenTest, OpenProject, Rerun, Debug, Compare, Browse, Query,
    Credentials);
{$SCOPEDENUMS OFF}

  /// <summary>Treffer unter der Maus.</summary>
  TAtlasTestResultsHit = record
    /// <summary>Art des Treffers.</summary>
    Kind: TAtlasTestResultsHitKind;
    /// <summary>Zeile bzw. Fehlschlag; -1 sonst.</summary>
    Index: Integer;
    /// <summary>Treffer der Art AKind mit Index AIndex.</summary>
    class function Create(AKind: TAtlasTestResultsHitKind; AIndex: Integer): TAtlasTestResultsHit; static;
    /// <summary>Treffer des Knopfs AButton.</summary>
    class function OfButton(AButton: TAtlasTestResultsButton): TAtlasTestResultsHit; static;
    /// <summary>Knopf des Treffers; False bei allem anderen.</summary>
    function Button(out AButton: TAtlasTestResultsButton): Boolean;
    /// <summary>Löst ein Klick etwas aus (Zeiger als Hand)?</summary>
    function Reacts: Boolean;
  end;

  /// <summary>Raster der Kachel von oben nach unten: Zeilen, Fehlschläge, „… weitere“, langsamste Tests, Knöpfe.
  /// </summary>
  TAtlasTestResultsLayout = record
  public const
    /// <summary>Rand links und rechts.</summary>
    cIndent = 8;
    /// <summary>Höhe der Zeile des lokalen Laufs.</summary>
    cLineHeight = 22;
    /// <summary>Höhe der Zeile des Build-Servers.</summary>
    cCiLineHeight = 20;
    /// <summary>Abstand zwischen zwei Projekten.</summary>
    cRowGap = 4;
    /// <summary>Abstand vor den Fehlschlägen.</summary>
    cListGap = 6;
    /// <summary>Höhe eines Fehlschlags.</summary>
    cFailureHeight = 38;
    /// <summary>Höhe von „… weitere“ und der Überschrift „Langsamste Tests“.</summary>
    cMoreHeight = 20;
    /// <summary>Höhe eines der langsamsten Tests (#1772).</summary>
    cSlowHeight = 20;
    /// <summary>Höhe des Streifens mit den Knöpfen.</summary>
    cButtonsHeight = 30;
  strict private
    /// <summary>Gezeigter Stand.</summary>
    FView: TAtlasTestResultsView;
    /// <summary>Rechnet ein Maß auf die Auflösung des Bildschirms um.</summary>
    FScale: TFunc<Integer, Integer>;
    /// <summary>Zeile auf der Höhe AY; sonst None.</summary>
    function RowHit(AY: Integer): TAtlasTestResultsHit;
  public
    /// <summary>Raster zu AView; AScale rechnet ein Maß auf die Auflösung um.</summary>
    class function Create(const AView: TAtlasTestResultsView; const AScale: TFunc<Integer, Integer>):
      TAtlasTestResultsLayout; static;
    /// <summary>Höhe der Zeile AIndex.</summary>
    function RowHeight(AIndex: Integer): Integer;
    /// <summary>Oberkante der Zeile AIndex.</summary>
    function RowTop(AIndex: Integer): Integer;
    /// <summary>Oberkante des Fehlschlags AIndex.</summary>
    function FailureTop(AIndex: Integer): Integer;
    /// <summary>Oberkante der Zeile AIndex der langsamsten Tests; die Überschrift steht darüber (#1772).</summary>
    function SlowTop(AIndex: Integer): Integer;
    /// <summary>Oberkante der Knöpfe.</summary>
    function ButtonsTop: Integer;
    /// <summary>Höhe der Kachel ohne Titelzeile.</summary>
    function Height: Integer;
    /// <summary>Zeile, Fehlschlag, langsamer Test oder „… weitere“ auf der Höhe AY; sonst None.</summary>
    function Hit(AY: Integer): TAtlasTestResultsHit;
  end;

  /// <summary>Folge eines Klicks.</summary>
  TAtlasTestResultsAction = record
    /// <summary>Was zu tun ist.</summary>
    Kind: TAtlasTestResultsActionKind;
    /// <summary>Danach gewählter Fehlschlag; -1 = keiner.</summary>
    Failure: Integer;
    /// <summary>Zeile, um die es geht.</summary>
    Row: TAtlasTestRow;
    /// <summary>Test für OpenTest, Debug und Compare.</summary>
    Item: TAtlasTestFailureItem;
    /// <summary>Tests für Rerun.</summary>
    Tests: TArray<string>;
    /// <summary>Führt die Aktion an ASource aus; None und Choose tun nichts.</summary>
    procedure Run(const ASource: IAtlasTestResultsSource);
  end;

  /// <summary>Stand der Kachel mit den Antworten auf Klick, Doppelklick und Hinweis.</summary>
  TAtlasTestResultsChoice = record
  strict private
    /// <summary>Aktion AKind für die Zeile ARow; der gewählte Fehlschlag bleibt.</summary>
    function ActionOf(AKind: TAtlasTestResultsActionKind; const ARow: TAtlasTestRow): TAtlasTestResultsAction;
    /// <summary>Klick auf den Knopf AButton für die gewählte Zeile ARow.</summary>
    function ButtonAction(AButton: TAtlasTestResultsButton; const ARow: TAtlasTestRow): TAtlasTestResultsAction;
    /// <summary>Gibt es, was AHit nennt?</summary>
    function Exists(const AHit: TAtlasTestResultsHit): Boolean;
  public
    /// <summary>Gezeigter Stand.</summary>
    View: TAtlasTestResultsView;
    /// <summary>Gewählter Fehlschlag in der Liste; -1 = keiner.</summary>
    Failure: Integer;
    /// <summary>Quelle der Kachel; nil = nichts geht.</summary>
    Source: IAtlasTestResultsSource;
    /// <summary>Gewählter Fehlschlag, ohne Wahl der erste lokale bzw. der erste überhaupt.</summary>
    function SelectedFailure(out AItem: TAtlasTestFailureItem): Boolean;
    /// <summary>Wird der Knopf AButton für die gewählte Zeile gezeigt?</summary>
    function ButtonVisible(AButton: TAtlasTestResultsButton): Boolean;
    /// <summary>Knopf nutzbar: Rerun mit Namen, Debug mit Fehlschlag, Browse mit Build.</summary>
    function ButtonEnabled(AButton: TAtlasTestResultsButton): Boolean;
    /// <summary>Klick auf AHit: Zeile wählen, Fehlschlag wählen, Knopf.</summary>
    function Click(const AHit: TAtlasTestResultsHit): TAtlasTestResultsAction;
    /// <summary>Doppelklick auf AHit: Fehlschlag und langsamer Test öffnen den Test, eine Zeile ihr Projekt.</summary>
    function DoubleClick(const AHit: TAtlasTestResultsHit): TAtlasTestResultsAction;
    /// <summary>Hinweis zum Treffer AHit.</summary>
    function Hint(const AHit: TAtlasTestResultsHit): string;
    /// <summary>Zeile des Kontextmenüs an AHit: die Zeile unter der Maus, sonst die gewählte; -1 ohne.</summary>
    function MenuRow(const AHit: TAtlasTestResultsHit): Integer;
    /// <summary>Eintrag AKind des Kontextmenüs für die Zeile ARow sichtbar? Abfrage und Zugang brauchen einen
    /// Build-Server.</summary>
    function MenuShows(AKind: TAtlasTestResultsActionKind; ARow: Integer): Boolean;
    /// <summary>Eintrag AKind des Kontextmenüs für die Zeile ARow; None, wenn es sie nicht mehr gibt.</summary>
    function MenuAction(AKind: TAtlasTestResultsActionKind; ARow: Integer): TAtlasTestResultsAction;
  end;

implementation

const
  /// <summary>Treffer je Knopf.</summary>
  cButtonHits: array[TAtlasTestResultsButton] of TAtlasTestResultsHitKind = (TAtlasTestResultsHitKind.Rerun,
    TAtlasTestResultsHitKind.Debug, TAtlasTestResultsHitKind.Compare, TAtlasTestResultsHitKind.Browse);
  /// <summary>Aktion je Knopf.</summary>
  cButtonActions: array[TAtlasTestResultsButton] of TAtlasTestResultsActionKind = (TAtlasTestResultsActionKind.Rerun,
    TAtlasTestResultsActionKind.Debug, TAtlasTestResultsActionKind.Compare, TAtlasTestResultsActionKind.Browse);

{ TAtlasTestResultsHit }

class function TAtlasTestResultsHit.Create(AKind: TAtlasTestResultsHitKind; AIndex: Integer): TAtlasTestResultsHit;
begin
  Result.Kind := AKind;
  Result.Index := AIndex;
end;

class function TAtlasTestResultsHit.OfButton(AButton: TAtlasTestResultsButton): TAtlasTestResultsHit;
begin
  Result := Create(cButtonHits[AButton], -1);
end;

function TAtlasTestResultsHit.Button(out AButton: TAtlasTestResultsButton): Boolean;
var
  mButton: TAtlasTestResultsButton;
begin
  Result := False;
  AButton := Low(TAtlasTestResultsButton);
  for mButton := Low(TAtlasTestResultsButton) to High(TAtlasTestResultsButton) do
  begin
    if cButtonHits[mButton] = Kind then
    begin
      AButton := mButton;
      Result := True;
    end;
  end;
end;

function TAtlasTestResultsHit.Reacts: Boolean;
var
  mButton: TAtlasTestResultsButton;
begin
  Result := (Kind in [TAtlasTestResultsHitKind.Row, TAtlasTestResultsHitKind.Failure]) or Button(mButton);
end;

{ TAtlasTestResultsLayout }

class function TAtlasTestResultsLayout.Create(const AView: TAtlasTestResultsView;
  const AScale: TFunc<Integer, Integer>): TAtlasTestResultsLayout;
begin
  Result.FView := AView;
  Result.FScale := AScale;
end;

function TAtlasTestResultsLayout.RowHeight(AIndex: Integer): Integer;
begin
  Result := FScale(cLineHeight) + FScale(cRowGap);
  if (AIndex >= 0) and (AIndex <= High(FView.Rows)) and FView.Rows[AIndex].HasCi then
  begin
    Inc(Result, FScale(cCiLineHeight));
  end;
end;

function TAtlasTestResultsLayout.RowTop(AIndex: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := FScale(cIndent) div 2;
  for mIndex := 0 to AIndex - 1 do
  begin
    Inc(Result, RowHeight(mIndex));
  end;
end;

function TAtlasTestResultsLayout.FailureTop(AIndex: Integer): Integer;
begin
  Result := RowTop(Length(FView.Rows)) + FScale(cListGap) + AIndex * FScale(cFailureHeight);
end;

function TAtlasTestResultsLayout.SlowTop(AIndex: Integer): Integer;
begin
  Result := FailureTop(Length(FView.Failures));
  if FView.More > 0 then
  begin
    Inc(Result, FScale(cMoreHeight));
  end;
  if Length(FView.Slowest) > 0 then
  begin
    Inc(Result, FScale(cMoreHeight));
  end;
  Inc(Result, AIndex * FScale(cSlowHeight));
end;

function TAtlasTestResultsLayout.ButtonsTop: Integer;
begin
  Result := SlowTop(Length(FView.Slowest));
end;

function TAtlasTestResultsLayout.Height: Integer;
begin
  if FView.Empty then
  begin
    Exit(FScale(cLineHeight) * 2 + FScale(cIndent));
  end;
  Result := ButtonsTop + FScale(cButtonsHeight) + FScale(cIndent) div 2;
end;

function TAtlasTestResultsLayout.RowHit(AY: Integer): TAtlasTestResultsHit;
var
  mIndex: Integer;
begin
  Result := TAtlasTestResultsHit.Create(TAtlasTestResultsHitKind.None, -1);
  for mIndex := 0 to High(FView.Rows) do
  begin
    if (AY >= RowTop(mIndex)) and (AY < RowTop(mIndex + 1)) then
    begin
      Result := TAtlasTestResultsHit.Create(TAtlasTestResultsHitKind.Row, mIndex);
    end;
  end;
end;

function TAtlasTestResultsLayout.Hit(AY: Integer): TAtlasTestResultsHit;
begin
  Result := RowHit(AY);
  if FView.Empty or (AY < FailureTop(0)) or (AY >= ButtonsTop) then
  begin
    Exit;
  end;
  // Von oben nach unten: Fehlschläge, „… weitere“ (mit der Überschrift darunter), langsamste Tests.
  if AY < FailureTop(Length(FView.Failures)) then
  begin
    Result := TAtlasTestResultsHit.Create(TAtlasTestResultsHitKind.Failure,
      (AY - FailureTop(0)) div FScale(cFailureHeight));
  end
  else if AY >= SlowTop(0) then
  begin
    Result := TAtlasTestResultsHit.Create(TAtlasTestResultsHitKind.Slow, (AY - SlowTop(0)) div FScale(cSlowHeight));
  end
  else if FView.More > 0 then
  begin
    Result := TAtlasTestResultsHit.Create(TAtlasTestResultsHitKind.More, -1);
  end;
end;

{ TAtlasTestResultsAction }

procedure TAtlasTestResultsAction.Run(const ASource: IAtlasTestResultsSource);
begin
  case Kind of
    TAtlasTestResultsActionKind.Select:
      ASource.Select(Row.Project);
    TAtlasTestResultsActionKind.OpenTest:
      ASource.OpenTest(Row, Item);
    TAtlasTestResultsActionKind.OpenProject:
      ASource.OpenProject(Row);
    TAtlasTestResultsActionKind.Rerun:
      ASource.RerunFailed(Row, Tests);
    TAtlasTestResultsActionKind.Debug:
      ASource.Debug(Row, Item);
    TAtlasTestResultsActionKind.Compare:
      ASource.Compare(Item);
    TAtlasTestResultsActionKind.Browse:
      ASource.Browse(Row);
    TAtlasTestResultsActionKind.Query:
      ASource.QueryNow(Row);
    TAtlasTestResultsActionKind.Credentials:
      ASource.Credentials(Row);
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
end;

{ TAtlasTestResultsChoice }

function TAtlasTestResultsChoice.ActionOf(AKind: TAtlasTestResultsActionKind; const ARow: TAtlasTestRow):
  TAtlasTestResultsAction;
begin
  Result := Default(TAtlasTestResultsAction);
  Result.Kind := AKind;
  Result.Failure := Failure;
  Result.Row := ARow;
end;

function TAtlasTestResultsChoice.ButtonAction(AButton: TAtlasTestResultsButton; const ARow: TAtlasTestRow):
  TAtlasTestResultsAction;
begin
  Result := ActionOf(TAtlasTestResultsActionKind.None, ARow);
  if ButtonEnabled(AButton) then
  begin
    Result.Kind := cButtonActions[AButton];
    Result.Tests := View.Rerun;
    SelectedFailure(Result.Item);
  end;
end;

function TAtlasTestResultsChoice.Exists(const AHit: TAtlasTestResultsHit): Boolean;
var
  mCount: Integer;
begin
  case AHit.Kind of
    TAtlasTestResultsHitKind.Row:
      mCount := Length(View.Rows);
    TAtlasTestResultsHitKind.Failure:
      mCount := Length(View.Failures);
    TAtlasTestResultsHitKind.Slow:
      mCount := Length(View.Slowest);
  else
    mCount := 0;
  end;
  Result := (AHit.Index >= 0) and (AHit.Index < mCount);
end;

function TAtlasTestResultsChoice.SelectedFailure(out AItem: TAtlasTestFailureItem): Boolean;
var
  mIndex: Integer;
begin
  AItem := Default(TAtlasTestFailureItem);
  if (Failure >= 0) and (Failure <= High(View.Failures)) then
  begin
    AItem := View.Failures[Failure];
    Exit(True);
  end;
  // Ohne Wahl: der erste Fehlschlag (zuerst lokale, sie haben Datei und Zeile).
  for mIndex := High(View.Failures) downto 0 do
  begin
    if View.Failures[mIndex].Local or ((mIndex = 0) and not AItem.Local) then
    begin
      AItem := View.Failures[mIndex];
    end;
  end;
  Result := Length(View.Failures) > 0;
end;

function TAtlasTestResultsChoice.ButtonVisible(AButton: TAtlasTestResultsButton): Boolean;
var
  mRow: TAtlasTestRow;
  mItem: TAtlasTestFailureItem;
begin
  Result := View.SelectedRow(mRow);
  if Result and (AButton = TAtlasTestResultsButton.Browse) then
  begin
    Result := mRow.HasCi;
  end
  else if Result and (AButton = TAtlasTestResultsButton.Compare) then
  begin
    // Nur, wenn das Modul Tests erwartet und erhalten des gewählten Fehlschlags kennt (#1779).
    Result := (Source <> nil) and SelectedFailure(mItem) and Source.CanCompare(mItem);
  end;
end;

function TAtlasTestResultsChoice.ButtonEnabled(AButton: TAtlasTestResultsButton): Boolean;
var
  mRow: TAtlasTestRow;
  mItem: TAtlasTestFailureItem;
begin
  Result := (Source <> nil) and ButtonVisible(AButton) and View.SelectedRow(mRow);
  if Result then
  begin
    case AButton of
      TAtlasTestResultsButton.Rerun:
        Result := Length(View.Rerun) > 0;
      TAtlasTestResultsButton.Debug, TAtlasTestResultsButton.Compare:
        Result := SelectedFailure(mItem);
    else
      Result := mRow.Ci.HasBuild;
    end;
  end;
end;

function TAtlasTestResultsChoice.Click(const AHit: TAtlasTestResultsHit): TAtlasTestResultsAction;
var
  mRow: TAtlasTestRow;
  mButton: TAtlasTestResultsButton;
begin
  Result := ActionOf(TAtlasTestResultsActionKind.None, Default(TAtlasTestRow));
  if (Source = nil) or not View.SelectedRow(mRow) then
  begin
    Exit;
  end;
  // Leerraum, die Zeile „… weitere“ und die langsamsten Tests (nur Doppelklick) sind keine Schaltflächen.
  if AHit.Button(mButton) then
  begin
    Result := ButtonAction(mButton, mRow);
  end
  else if (AHit.Kind = TAtlasTestResultsHitKind.Failure) and Exists(AHit) then
  begin
    Result := ActionOf(TAtlasTestResultsActionKind.Choose, mRow);
    Result.Failure := AHit.Index;
  end
  else if (AHit.Kind = TAtlasTestResultsHitKind.Row) and Exists(AHit) and (AHit.Index <> View.Selected) then
  begin
    Result := ActionOf(TAtlasTestResultsActionKind.Select, View.Rows[AHit.Index]);
    Result.Failure := -1;
  end;
end;

function TAtlasTestResultsChoice.DoubleClick(const AHit: TAtlasTestResultsHit): TAtlasTestResultsAction;
var
  mRow: TAtlasTestRow;
begin
  Result := ActionOf(TAtlasTestResultsActionKind.None, Default(TAtlasTestRow));
  if (Source = nil) or not View.SelectedRow(mRow) or not Exists(AHit) then
  begin
    Exit;
  end;
  case AHit.Kind of
    TAtlasTestResultsHitKind.Slow:
      begin
        Result := ActionOf(TAtlasTestResultsActionKind.OpenTest, mRow);
        Result.Item := TAtlasTrackerTestResultsText.SlowItem(View.Slowest[AHit.Index]);
      end;
    TAtlasTestResultsHitKind.Failure:
      begin
        Result := ActionOf(TAtlasTestResultsActionKind.OpenTest, mRow);
        Result.Failure := AHit.Index;
        Result.Item := View.Failures[AHit.Index];
      end;
    TAtlasTestResultsHitKind.Row:
      Result := ActionOf(TAtlasTestResultsActionKind.OpenProject, View.Rows[AHit.Index]);
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
end;

function TAtlasTestResultsChoice.Hint(const AHit: TAtlasTestResultsHit): string;
begin
  Result := '';
  if not Exists(AHit) then
  begin
    Exit;
  end;
  case AHit.Kind of
    TAtlasTestResultsHitKind.Row:
      Result := TAtlasTrackerTestResultsText.RowHint(View.Rows[AHit.Index]);
    TAtlasTestResultsHitKind.Failure:
      Result := TAtlasTrackerTestResultsText.FailureHint(View.Failures[AHit.Index]);
    TAtlasTestResultsHitKind.Slow:
      Result := View.Slowest[AHit.Index].Test;
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
end;

function TAtlasTestResultsChoice.MenuRow(const AHit: TAtlasTestResultsHit): Integer;
begin
  Result := View.Selected;
  if AHit.Kind = TAtlasTestResultsHitKind.Row then
  begin
    Result := AHit.Index;
  end;
end;

function TAtlasTestResultsChoice.MenuShows(AKind: TAtlasTestResultsActionKind; ARow: Integer): Boolean;
begin
  Result := (ARow >= 0) and (ARow <= High(View.Rows));
  if Result and (AKind in [TAtlasTestResultsActionKind.Query, TAtlasTestResultsActionKind.Credentials]) then
  begin
    Result := View.Rows[ARow].HasCi;
  end;
  if Result and (AKind = TAtlasTestResultsActionKind.Credentials) then
  begin
    Result := (Source <> nil) and Source.CanEnterCredentials;
  end;
end;

function TAtlasTestResultsChoice.MenuAction(AKind: TAtlasTestResultsActionKind; ARow: Integer):
  TAtlasTestResultsAction;
begin
  Result := ActionOf(TAtlasTestResultsActionKind.None, Default(TAtlasTestRow));
  if (Source <> nil) and (ARow >= 0) and (ARow <= High(View.Rows)) then
  begin
    Result := ActionOf(AKind, View.Rows[ARow]);
  end;
end;

end.
