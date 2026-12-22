/// <summary>Inhalt des Fensters „Atlas-Strukturvergleich“: Änderungen je Klasse und Methode, darunter der
/// Zeilenunterschied des gewählten Elements.</summary>
/// <remarks>
/// Inhalt des Fensters „Atlas-Strukturvergleich“ (#3954), von oben nach unten: Überschrift mit Datei und Ständen,
/// Befehl „Zeilenvergleich …“, Suche, Liste (Zeichen, Element, Änderung), Zeilenunterschied nur des gewählten Elements,
/// Statuszeile mit der Zahl der ausgeblendeten Elemente und Tastenzeile.
/// - Enter oder Doppelklick meldet OnShowPlace für die Stelle im neuen Stand.
/// - Lässt sich nicht nach Struktur vergleichen (Syntaxfehler, kein Delphi-Quelltext, kein Server), steht der Grund
///   anstelle der Liste und unten der Zeilenvergleich der ganzen Datei.
/// Aufbau, Suche, Auswahl und Tasten kommen von TAtlasListDetailsFrame, Regeln und Texte der Zeilen aus
/// Atlas.IDE.VersionControl.StructureView.Hosting.View. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.VersionControl.StructureView.Hosting.Frame;

interface

uses
  System.Classes,
  Vcl.StdCtrls,
  Atlas.Vcl.Forms.ListDetailsFrame,
  Atlas.IDE.VersionControl.StructureView.Contract;

type
  /// <summary>Die Stelle von AChange im Editor zeigen.</summary>
  TAtlasStructureChangeEvent = procedure(Sender: TObject; const AChange: TAtlasStructureChange) of object;

  /// <summary>Inhalt des Fensters „Atlas-Strukturvergleich“.</summary>
  TAtlasStructureFrame = class(TAtlasListDetailsFrame)
  private type
    /// <summary>Stand des Frames: beide Fassungen, Antwort, gezeigte Zeilen, Zeilenvergleich ohne Struktur und der
    /// Hinweis hinter der Statuszeile ('' ohne).</summary>
    TData = record
      Versions: TAtlasStructureVersions;
      Answer: TAtlasStructureAnswer;
      Shown: TAtlasStructureChanges;
      WholeDiff: string;
      Notice: string;
    end;
  private
    FTextCompare: TButton;
    FData: TData;
    FOnTextCompare: TNotifyEvent;
    FOnShowPlace: TAtlasStructureChangeEvent;
    /// <summary>Meldet OnTextCompare.</summary>
    procedure TextCompareClick(Sender: TObject);
  protected
    /// <inheritdoc/>
    procedure BuildHeader; override;
    /// <inheritdoc/>
    function Columns: TArray<TAtlasListDetailsColumn>; override;
    /// <inheritdoc/>
    function RowsFor(const ASearch: string): TArray<TAtlasListDetailsRow>; override;
    /// <inheritdoc/>
    function DetailsText(AIndex: Integer): string; override;
    /// <inheritdoc/>
    function EmptyText: string; override;
    /// <inheritdoc/>
    procedure RunRow(AIndex: Integer); override;
    /// <inheritdoc/>
    procedure UpdateDisplay; override;
  public
    /// <inheritdoc/>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Neue Fassungen: Überschrift setzen und den Vergleich ankündigen.</summary>
    procedure SetVersions(const AVersions: TAtlasStructureVersions);
    /// <summary>Ergebnis des Vergleichs; die Auswahl bleibt.</summary>
    procedure SetAnswer(const AAnswer: TAtlasStructureAnswer);
    /// <summary>Grund AMessage anstelle der Liste, unten der Zeilenvergleich der ganzen Datei.</summary>
    procedure ShowWholeDiff(const AMessage: string);
    /// <summary>Hinweis hinter der Statuszeile bis zum nächsten Ergebnis.</summary>
    procedure ShowNotice(const AText: string);
    /// <summary>Verglichene Fassungen.</summary>
    property Versions: TAtlasStructureVersions read FData.Versions;
    /// <summary>Schaltfläche „Zeilenvergleich …“.</summary>
    property TextCompareButton: TButton read FTextCompare;
    /// <summary>Zeigt beide Fassungen der ganzen Datei als Zeilenvergleich.</summary>
    property OnTextCompare: TNotifyEvent read FOnTextCompare write FOnTextCompare;
    /// <summary>Zeigt die Stelle der gewählten Zeile im Editor.</summary>
    property OnShowPlace: TAtlasStructureChangeEvent read FOnShowPlace write FOnShowPlace;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  Vcl.Menus,
  Atlas.IDE.VersionControl.StructureView.Hosting.View,
  Atlas.IDE.VersionControl.StructureView.Hosting.Texts;

const
  // Logische Pixel bei 96 dpi.
  cMarkWidth = 28;
  cElementWidth = 260;
  cChangeWidth = 220;
  cSeparator = ' · ';

function UiText(AId: TAtlasStructureTextId): string;
begin
  Result := TAtlasStructureTexts.Text(AId);
end;

{ TAtlasStructureFrame }

constructor TAtlasStructureFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Search.Edit.TextHint := UiText(TAtlasStructureTextId.SearchHint);
  Keys.Caption := UiText(TAtlasStructureTextId.Keys);
  // Quelltext: Festbreite.
  Details.Font.Name := 'Consolas';
  ShowMessage(UiText(TAtlasStructureTextId.NothingYet));
end;

procedure TAtlasStructureFrame.BuildHeader;
begin
  FTextCompare := AddCommand(UiText(TAtlasStructureTextId.TextCompare), Vcl.Menus.ShortCut(Ord('T'), [ssCtrl]),
    TextCompareClick);
  FTextCompare.Enabled := False;
end;

function TAtlasStructureFrame.Columns: TArray<TAtlasListDetailsColumn>;
begin
  Result := TArray<TAtlasListDetailsColumn>.Create(
    TAtlasListDetailsColumn.Make('', cMarkWidth),
    TAtlasListDetailsColumn.Make(UiText(TAtlasStructureTextId.ColElement), cElementWidth),
    TAtlasListDetailsColumn.Make(UiText(TAtlasStructureTextId.ColChange), cChangeWidth));
end;

function TAtlasStructureFrame.RowsFor(const ASearch: string): TArray<TAtlasListDetailsRow>;
var
  mIndex: Integer;
begin
  FData.Shown := TAtlasStructureCompareView.Matching(FData.Answer.Changes, ASearch);
  Result := nil;
  SetLength(Result, Length(FData.Shown));
  for mIndex := 0 to High(FData.Shown) do
  begin
    Result[mIndex] := TAtlasListDetailsRow.Make(TAtlasStructureCompareView.Key(FData.Shown[mIndex]),
      TAtlasStructureCompareView.Cells(FData.Shown[mIndex]));
  end;
end;

function TAtlasStructureFrame.DetailsText(AIndex: Integer): string;
begin
  Result := TAtlasStructureCompareView.Details(FData.Versions, FData.Shown[AIndex]);
end;

function TAtlasStructureFrame.EmptyText: string;
begin
  Result := UiText(TAtlasStructureTextId.NoMatch);
  if FData.Answer.Changes = nil then
  begin
    Result := UiText(TAtlasStructureTextId.NoChanges);
  end;
end;

procedure TAtlasStructureFrame.RunRow(AIndex: Integer);
begin
  if Assigned(FOnShowPlace) then
  begin
    FOnShowPlace(Self, FData.Shown[AIndex]);
  end;
end;

procedure TAtlasStructureFrame.UpdateDisplay;
var
  mStatus: string;
begin
  inherited UpdateDisplay;
  mStatus := '';
  if FData.Answer.Parsed then
  begin
    mStatus := TAtlasStructureCompareView.Summary(FData.Answer);
  end
  else if FData.WholeDiff <> '' then
  begin
    Details.Text := FData.WholeDiff;
  end;
  Status.Caption := string.Join(cSeparator, [mStatus, FData.Notice]).Trim([' ', '·']);
end;

{ Zustand }

procedure TAtlasStructureFrame.SetVersions(const AVersions: TAtlasStructureVersions);
begin
  FData := Default(TData);
  FData.Versions := AVersions;
  Heading.Caption := TAtlasStructureCompareView.Heading(AVersions);
  FTextCompare.Enabled := True;
  ShowMessage(UiText(TAtlasStructureTextId.Loading));
end;

procedure TAtlasStructureFrame.SetAnswer(const AAnswer: TAtlasStructureAnswer);
begin
  FData.Answer := AAnswer;
  FData.WholeDiff := '';
  FData.Notice := '';
  ShowRows;
end;

procedure TAtlasStructureFrame.ShowWholeDiff(const AMessage: string);
begin
  FData.Answer := Default(TAtlasStructureAnswer);
  FData.WholeDiff := TAtlasStructureCompareView.WholeDiff(FData.Versions);
  FData.Notice := '';
  ShowMessage(AMessage);
end;

procedure TAtlasStructureFrame.ShowNotice(const AText: string);
begin
  FData.Notice := AText;
  UpdateDisplay;
end;

{ Ereignisse }

procedure TAtlasStructureFrame.TextCompareClick(Sender: TObject);
begin
  if Assigned(FOnTextCompare) then
  begin
    FOnTextCompare(Self);
  end;
end;

end.
