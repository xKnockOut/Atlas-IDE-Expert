/// <summary>Kern des Fensters „Projektänderungen“ ohne VCL und Open Tools API: Antwort lesen, Argumente bauen und Wert
/// nach „Rückgängig“.</summary>
/// <remarks>
/// Fenster „Projektänderungen“ (#561), Kern ohne VCL und Open Tools API:
///   - TAtlasProjectChangesReader liest die Antwort von atlas.server.projectChanges, baut die Argumente des Befehls
///     und macht aus den Bytes einer Projektdatei aus der Versionsverwaltung den Text.
///   - TAtlasProjectChangeUndo sagt, welchen Wert eine Ebene nach „Rückgängig“ bekommt (Eintrag entfernen oder
///     wieder aufnehmen, alten Wert setzen); gesetzt wird er über die Projektoptionen der IDE, nicht im Text der
///     Datei.</remarks>
unit Atlas.IDE.Build.ProjectChanges.View;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Build.ProjectChanges.Contract;

type
  TAtlasProjectChangesReader = record
  public
    /// <summary>Antwort von atlas.server.projectChanges; False bei null oder unlesbarer Antwort.</summary>
    class function FromJson(const AValue: TJSONValue; out ASet: TAtlasProjectChangeSet): Boolean; static;
    /// <summary>Wie FromJson, aus dem Text der Antwort.</summary>
    class function FromText(const AText: string; out ASet: TAtlasProjectChangeSet): Boolean; static;
    /// <summary>Argumente des Befehls als JSON-Array: Projektdatei und Stand davor.</summary>
    class function Arguments(const AProject, AOldText: string): string; static;
    /// <summary>Text einer Projektdatei aus ihren Bytes (BOM wird erkannt, sonst UTF-8).</summary>
    class function TextOfBytes(const ABytes: TBytes): string; static;
    /// <summary>Kern für die IDE-Seite: FromText und Arguments.</summary>
    class function Logic: TAtlasProjectChangesLogic; static;
  end;

  TAtlasProjectChangeUndo = record
  public
    /// <summary>Neuer Wert der Option auf einer Ebene, deren eigener Wert ACurrent ist; False, wenn die Änderung
    /// dort nichts zum Zurücknehmen findet (Eintrag nicht in der Liste) oder keine Option ist.</summary>
    class function NewValue(const AChange: TAtlasProjectChange; const ACurrent: string;
      out ANew: string): Boolean; static;
  end;

implementation

const
  cKindNames: array[TAtlasProjectChangeKind] of string = ('entryAdded', 'entryRemoved', 'valueSet', 'valueChanged',
    'valueRemoved', '');

function KindOf(const AName: string): TAtlasProjectChangeKind;
var
  mKind: TAtlasProjectChangeKind;
begin
  Result := TAtlasProjectChangeKind.Other;
  for mKind := Low(TAtlasProjectChangeKind) to High(TAtlasProjectChangeKind) do
  begin
    if (cKindNames[mKind] <> '') and (cKindNames[mKind] = AName) then
    begin
      Result := mKind;
    end;
  end;
end;

function SiteOf(const AEntry: TJSONValue): TAtlasProjectChangeSite;
begin
  Result := Default(TAtlasProjectChangeSite);
  if AEntry is TJSONObject then
  begin
    Result.Known := True;
    Result.IsBase := TJSONObject(AEntry).GetValue<Boolean>('base', False);
    Result.Config := TJSONObject(AEntry).GetValue<string>('config', '');
    Result.Platform := TJSONObject(AEntry).GetValue<string>('platform', '');
  end;
end;

function ColumnOf(const AEntry: TJSONObject): TAtlasProjectChangeColumn;
begin
  Result := Default(TAtlasProjectChangeColumn);
  Result.Config := AEntry.GetValue<string>('config', '');
  Result.Platform := AEntry.GetValue<string>('platform', '');
  Result.Site := SiteOf(AEntry.GetValue('site'));
end;

function ChangeOf(const AEntry: TJSONObject): TAtlasProjectChange;
var
  mColumns: TJSONValue;
  mItem: TJSONValue;
begin
  Result := Default(TAtlasProjectChange);
  Result.Kind := KindOf(AEntry.GetValue<string>('kind', ''));
  Result.Option := AEntry.GetValue<string>('option', '');
  Result.Item := AEntry.GetValue<string>('item', '');
  Result.OldValue := AEntry.GetValue<string>('oldValue', '');
  Result.NewValue := AEntry.GetValue<string>('newValue', '');
  Result.Scope := AEntry.GetValue<string>('scope', '');
  Result.Text := AEntry.GetValue<string>('text', '');
  Result.CanUndo := AEntry.GetValue<Boolean>('undo', False);
  mColumns := AEntry.GetValue('columns');
  if mColumns is TJSONArray then
  begin
    for mItem in TJSONArray(mColumns) do
    begin
      if mItem is TJSONObject then
      begin
        Result.Columns := Result.Columns + [ColumnOf(TJSONObject(mItem))];
      end;
    end;
  end;
end;

{ TAtlasProjectChangesReader }

class function TAtlasProjectChangesReader.FromJson(const AValue: TJSONValue;
  out ASet: TAtlasProjectChangeSet): Boolean;
var
  mChanges: TJSONValue;
  mItem: TJSONValue;
begin
  ASet := Default(TAtlasProjectChangeSet);
  Result := AValue is TJSONObject;
  if not Result then
  begin
    Exit;
  end;
  mChanges := TJSONObject(AValue).GetValue('changes');
  Result := mChanges is TJSONArray;
  if not Result then
  begin
    Exit;
  end;
  for mItem in TJSONArray(mChanges) do
  begin
    if mItem is TJSONObject then
    begin
      ASet.Changes := ASet.Changes + [ChangeOf(TJSONObject(mItem))];
    end;
  end;
  ASet.Hidden := TJSONObject(AValue).GetValue<Integer>('hidden', 0);
  ASet.HiddenText := TJSONObject(AValue).GetValue<string>('hiddenText', '');
end;

class function TAtlasProjectChangesReader.FromText(const AText: string; out ASet: TAtlasProjectChangeSet): Boolean;
var
  mRoot: TJSONValue;
begin
  ASet := Default(TAtlasProjectChangeSet);
  mRoot := nil;
  if AText <> '' then
  begin
    mRoot := TJSONObject.ParseJSONValue(AText);
  end;
  try
    Result := FromJson(mRoot, ASet);
  finally
    mRoot.Free;
  end;
end;

class function TAtlasProjectChangesReader.Arguments(const AProject, AOldText: string): string;
var
  mArguments: TJSONArray;
  mOptions: TJSONObject;
begin
  mOptions := TJSONObject.Create;
  mOptions.AddPair('file', AProject);
  mOptions.AddPair('oldText', AOldText);
  mArguments := TJSONArray.Create;
  try
    mArguments.AddElement(mOptions);
    Result := mArguments.ToJSON([]);
  finally
    mArguments.Free;
  end;
end;

class function TAtlasProjectChangesReader.TextOfBytes(const ABytes: TBytes): string;
var
  mEncoding: TEncoding;
  mOffset: Integer;
begin
  mEncoding := nil;
  mOffset := TEncoding.GetBufferEncoding(ABytes, mEncoding, TEncoding.UTF8);
  Result := mEncoding.GetString(ABytes, mOffset, Length(ABytes) - mOffset);
end;

class function TAtlasProjectChangesReader.Logic: TAtlasProjectChangesLogic;
begin
  Result := Default(TAtlasProjectChangesLogic);
  Result.Read :=
    function(const AText: string; out ASet: TAtlasProjectChangeSet): Boolean
    begin
      Result := FromText(AText, ASet);
    end;
  Result.Arguments :=
    function(const AProject, AOldText: string): string
    begin
      Result := Arguments(AProject, AOldText);
    end;
end;

{ TAtlasProjectChangeUndo }

/// <summary>Einträge der Liste ohne Beachtung leerer Teile.</summary>
function ListEntries(const AValue: string): TArray<string>;
var
  mPart: string;
begin
  Result := nil;
  for mPart in AValue.Split([';']) do
  begin
    if mPart.Trim <> '' then
    begin
      Result := Result + [mPart.Trim];
    end;
  end;
end;

function WithoutEntry(const AValue, AItem: string; out AFound: Boolean): string;
var
  mKept: TArray<string>;
  mEntry: string;
begin
  mKept := nil;
  AFound := False;
  for mEntry in ListEntries(AValue) do
  begin
    if SameText(mEntry, AItem) then
    begin
      AFound := True;
    end
    else
    begin
      mKept := mKept + [mEntry];
    end;
  end;
  Result := string.Join(';', mKept);
end;

function WithEntry(const AValue, AOption, AItem: string): string;
var
  mFound: Boolean;
begin
  WithoutEntry(AValue, AItem, mFound);
  Result := AValue;
  if mFound then
  begin
    Exit;
  end;
  // Ohne eigenen Wert erbt die Ebene weiter: Der Platzhalter der Option bleibt am Ende.
  if ListEntries(AValue) = nil then
  begin
    Result := AItem + ';$(' + AOption + ')';
  end
  else
  begin
    Result := AItem + ';' + AValue;
  end;
end;

class function TAtlasProjectChangeUndo.NewValue(const AChange: TAtlasProjectChange; const ACurrent: string;
  out ANew: string): Boolean;
begin
  ANew := ACurrent;
  Result := AChange.CanUndo and (AChange.Option <> '');
  if not Result then
  begin
    Exit;
  end;
  case AChange.Kind of
    TAtlasProjectChangeKind.EntryAdded:
      ANew := WithoutEntry(ACurrent, AChange.Item, Result);
    TAtlasProjectChangeKind.EntryRemoved:
      ANew := WithEntry(ACurrent, AChange.Option, AChange.Item);
    TAtlasProjectChangeKind.ValueChanged, TAtlasProjectChangeKind.ValueRemoved:
      ANew := AChange.OldValue;
    TAtlasProjectChangeKind.ValueSet:
      ANew := '';
  else
    Result := False;
  end;
end;

end.
