/// <summary>Spalten des Haltepunktfensters: Reihenfolge, Sichtbarkeit und Breite als Text.</summary>
/// <remarks>
/// Haltepunktfenster (#863), Spaltenanordnung ohne VCL und Open Tools API: als Text z. B.
/// "enabled:24,location:260,-group:90" (Minus: ausgeblendet). Unbekannte und doppelte Spalten entfallen, fehlende
/// kommen hinten mit ihrer Vorgabe dazu. Zeilen, Filter und Gruppen: Atlas.IDE.Debugger.Debug.Contract.BreakpointList.
/// </remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.BreakpointColumns;

interface

type
  {$SCOPEDENUMS ON}
  /// <summary>Spalten des Haltepunktfensters.</summary>
  TAtlasBreakpointColumn = (Enabled, Location, Condition, PassCount, Hits, Tags, Group, SetName, Rules);
  {$SCOPEDENUMS OFF}
  /// <summary>Eine Spalte in der Anordnung.</summary>
  TAtlasBreakpointColumnInfo = record
    Column: TAtlasBreakpointColumn;
    Visible: Boolean;
    Width: Integer;
  end;

  /// <summary>Anordnung der Spalten von links nach rechts.</summary>
  TAtlasBreakpointColumns = record
  public const
    cMinWidth = 16;
    cMaxWidth = 2000;
  public
    Items: TArray<TAtlasBreakpointColumnInfo>;
    /// <summary>Alle Spalten sichtbar in der Reihenfolge der Aufzählung mit ihrer Vorgabebreite.</summary>
    class function Default: TAtlasBreakpointColumns; static;
    /// <summary>Breite der Spalte AColumn ohne gespeicherte Anordnung.</summary>
    class function DefaultWidth(AColumn: TAtlasBreakpointColumn): Integer; static;
    /// <summary>Name der Spalte AColumn in der Ablage.</summary>
    class function Name(AColumn: TAtlasBreakpointColumn): string; static;
    /// <summary>Spalte zum Namen AName (ohne Groß- und Kleinschreibung); False, wenn es keine gibt.</summary>
    class function TryColumn(const AName: string; out AColumn: TAtlasBreakpointColumn): Boolean; static;
    /// <summary>Liest den Text von ToText; Unbrauchbares entfällt, fehlende Spalten hinten mit Vorgabe.</summary>
    class function Parse(const AText: string): TAtlasBreakpointColumns; static;
    /// <summary>Anordnung als Text zum Speichern: Name und Breite je Spalte, ausgeblendete markiert.</summary>
    function ToText: string;
    /// <summary>Position der Spalte AColumn in der Anordnung; -1 ohne.</summary>
    function IndexOf(AColumn: TAtlasBreakpointColumn): Integer;
    /// <summary>Ist die Spalte AColumn sichtbar?</summary>
    function IsVisible(AColumn: TAtlasBreakpointColumn): Boolean;
    /// <summary>Blendet die Spalte AColumn ein oder aus.</summary>
    procedure SetVisible(AColumn: TAtlasBreakpointColumn; AVisible: Boolean);
    /// <summary>Setzt die Breite der Spalte AColumn, begrenzt auf den erlaubten Bereich.</summary>
    procedure SetWidth(AColumn: TAtlasBreakpointColumn; AWidth: Integer);
    /// <summary>AColumn an die Stelle AIndex schieben (die übrigen rücken nach).</summary>
    procedure MoveTo(AColumn: TAtlasBreakpointColumn; AIndex: Integer);
  end;

implementation

uses
  System.SysUtils;

const
  cColumnSeparator = ',';
  cWidthSeparator = ':';
  cHiddenMark = '-';
  cWideColumn = 260;
  cMiddleColumn = 160;
  cNarrowColumn = 70;
  cCheckColumn = 24;
  cColumnNames: array[TAtlasBreakpointColumn] of string = ('enabled', 'location', 'condition', 'passCount',
    'hits', 'tags', 'group', 'set', 'rules');

{ TAtlasBreakpointColumns }

class function TAtlasBreakpointColumns.DefaultWidth(AColumn: TAtlasBreakpointColumn): Integer;
begin
  case AColumn of
    TAtlasBreakpointColumn.Enabled:
      Result := cCheckColumn;
    TAtlasBreakpointColumn.Location:
      Result := cWideColumn;
    TAtlasBreakpointColumn.Condition, TAtlasBreakpointColumn.Tags, TAtlasBreakpointColumn.Rules:
      Result := cMiddleColumn;
  else
    Result := cNarrowColumn;
  end;
end;

class function TAtlasBreakpointColumns.Name(AColumn: TAtlasBreakpointColumn): string;
begin
  Result := cColumnNames[AColumn];
end;

class function TAtlasBreakpointColumns.TryColumn(const AName: string; out AColumn: TAtlasBreakpointColumn): Boolean;
var
  mColumn: TAtlasBreakpointColumn;
begin
  for mColumn := Low(TAtlasBreakpointColumn) to High(TAtlasBreakpointColumn) do
  begin
    if SameText(cColumnNames[mColumn], Trim(AName)) then
    begin
      AColumn := mColumn;
      Exit(True);
    end;
  end;
  AColumn := TAtlasBreakpointColumn.Enabled;
  Result := False;
end;

function DefaultInfo(AColumn: TAtlasBreakpointColumn): TAtlasBreakpointColumnInfo;
begin
  Result.Column := AColumn;
  Result.Visible := True;
  Result.Width := TAtlasBreakpointColumns.DefaultWidth(AColumn);
end;

class function TAtlasBreakpointColumns.Default: TAtlasBreakpointColumns;
var
  mColumn: TAtlasBreakpointColumn;
begin
  Result.Items := nil;
  for mColumn := Low(TAtlasBreakpointColumn) to High(TAtlasBreakpointColumn) do
  begin
    Result.Items := Result.Items + [DefaultInfo(mColumn)];
  end;
end;

function ClampWidth(AWidth: Integer): Integer;
begin
  Result := AWidth;
  if Result < TAtlasBreakpointColumns.cMinWidth then
  begin
    Result := TAtlasBreakpointColumns.cMinWidth;
  end;
  if Result > TAtlasBreakpointColumns.cMaxWidth then
  begin
    Result := TAtlasBreakpointColumns.cMaxWidth;
  end;
end;

function TryParseItem(const APart: string; out AInfo: TAtlasBreakpointColumnInfo): Boolean;
var
  mText, mName, mWidth: string;
  mColon, mValue: Integer;
begin
  mText := Trim(APart);
  AInfo := DefaultInfo(TAtlasBreakpointColumn.Enabled);
  AInfo.Visible := not mText.StartsWith(cHiddenMark);
  if not AInfo.Visible then
  begin
    mText := mText.Substring(Length(cHiddenMark));
  end;
  mColon := mText.IndexOf(cWidthSeparator);
  mName := mText;
  mWidth := '';
  if mColon >= 0 then
  begin
    mName := mText.Substring(0, mColon);
    mWidth := mText.Substring(mColon + 1);
  end;
  Result := TAtlasBreakpointColumns.TryColumn(mName, AInfo.Column);
  AInfo.Width := TAtlasBreakpointColumns.DefaultWidth(AInfo.Column);
  if Result and TryStrToInt(Trim(mWidth), mValue) then
  begin
    AInfo.Width := ClampWidth(mValue);
  end;
end;

class function TAtlasBreakpointColumns.Parse(const AText: string): TAtlasBreakpointColumns;
var
  mPart: string;
  mInfo: TAtlasBreakpointColumnInfo;
  mColumn: TAtlasBreakpointColumn;
begin
  Result.Items := nil;
  for mPart in AText.Split([cColumnSeparator]) do
  begin
    if TryParseItem(mPart, mInfo) and (Result.IndexOf(mInfo.Column) < 0) then
    begin
      Result.Items := Result.Items + [mInfo];
    end;
  end;
  for mColumn := Low(TAtlasBreakpointColumn) to High(TAtlasBreakpointColumn) do
  begin
    if Result.IndexOf(mColumn) < 0 then
    begin
      Result.Items := Result.Items + [DefaultInfo(mColumn)];
    end;
  end;
end;

function TAtlasBreakpointColumns.ToText: string;
var
  mInfo: TAtlasBreakpointColumnInfo;
  mParts: TArray<string>;
  mPart: string;
begin
  mParts := nil;
  for mInfo in Items do
  begin
    mPart := Name(mInfo.Column) + cWidthSeparator + IntToStr(mInfo.Width);
    if not mInfo.Visible then
    begin
      mPart := cHiddenMark + mPart;
    end;
    mParts := mParts + [mPart];
  end;
  Result := string.Join(cColumnSeparator, mParts);
end;

function TAtlasBreakpointColumns.IndexOf(AColumn: TAtlasBreakpointColumn): Integer;
begin
  for Result := 0 to High(Items) do
  begin
    if Items[Result].Column = AColumn then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

function TAtlasBreakpointColumns.IsVisible(AColumn: TAtlasBreakpointColumn): Boolean;
var
  mIndex: Integer;
begin
  mIndex := IndexOf(AColumn);
  Result := (mIndex >= 0) and Items[mIndex].Visible;
end;

procedure TAtlasBreakpointColumns.SetVisible(AColumn: TAtlasBreakpointColumn; AVisible: Boolean);
var
  mIndex: Integer;
begin
  mIndex := IndexOf(AColumn);
  if mIndex >= 0 then
  begin
    Items[mIndex].Visible := AVisible;
  end;
end;

procedure TAtlasBreakpointColumns.SetWidth(AColumn: TAtlasBreakpointColumn; AWidth: Integer);
var
  mIndex: Integer;
begin
  mIndex := IndexOf(AColumn);
  if mIndex >= 0 then
  begin
    Items[mIndex].Width := ClampWidth(AWidth);
  end;
end;

procedure TAtlasBreakpointColumns.MoveTo(AColumn: TAtlasBreakpointColumn; AIndex: Integer);
var
  mFrom: Integer;
  mInfo: TAtlasBreakpointColumnInfo;
begin
  mFrom := IndexOf(AColumn);
  if mFrom < 0 then
  begin
    Exit;
  end;
  mInfo := Items[mFrom];
  Delete(Items, mFrom, 1);
  if AIndex < 0 then
  begin
    AIndex := 0;
  end;
  if AIndex > Length(Items) then
  begin
    AIndex := Length(Items);
  end;
  Insert(mInfo, Items, AIndex);
end;

end.
