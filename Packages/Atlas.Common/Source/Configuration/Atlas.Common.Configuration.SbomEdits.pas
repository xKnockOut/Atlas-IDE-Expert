unit Atlas.Common.Configuration.SbomEdits;

// Eine Bibliothek in sbom.components einer atlas.json eintragen (#3614, Korrektur „In atlas.json ergänzen“ von
// sbom-component-incomplete). Der übrige Text bleibt unverändert: Fehlt "sbom", kommt der Abschnitt ans Ende der
// Datei, fehlt "components", die Liste ans Ende von "sbom", sonst der Eintrag ans Ende der Liste. Die Änderung
// ist ein Bereich des Texts (Offsets ab 0, UTF-16-Einheiten); die Zeilenumbrüche der Datei bleiben erhalten.

interface

uses
  Atlas.Common.Configuration.Contract;

type
  /// <summary>Ersetzt Removed Zeichen ab Offset durch NewText.</summary>
  TSbomSettingsEdit = record
    Offset: Integer;
    Removed: Integer;
    NewText: string;
  end;

  TSbomSettingsEdits = class
  public
    /// <summary>Änderung, die AEntry in sbom.components von AText einträgt; match, name, version und license stehen
    /// immer da (leer = noch auszufüllen), supplier und purl nur mit Wert. False, wenn AText kein JSON-Objekt ist
    /// oder "sbom" bzw. "components" etwas anderes als ein Objekt bzw. eine Liste ist.</summary>
    class function AddComponent(const AText: string; const AEntry: TSbomComponentSetting;
      out AEdit: TSbomSettingsEdit): Boolean; static;
    /// <summary>AText mit angewandter Änderung.</summary>
    class function Applied(const AText: string; const AEdit: TSbomSettingsEdit): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Configuration.Internals.JsonTree,
  Atlas.Text.Lines;

const
  /// <summary>Tiefe von "sbom" und "components" unter der Wurzel.</summary>
  cSbomLevel = 1;
  cComponentsLevel = 2;
  cEntryLevel = 3;

function Indent(ALevel: Integer): string;
begin
  Result := DupeString('  ', ALevel);
end;

/// <summary>AValue als JSON-Text mit Anführungszeichen.</summary>
function Quoted(const AValue: string): string;
var
  mChar: Char;
begin
  Result := '"';
  for mChar in AValue do
  begin
    case mChar of
      '"':
        Result := Result + '\"';
      '\':
        Result := Result + '\\';
      #9:
        Result := Result + '\t';
      #10:
        Result := Result + '\n';
      #13:
        Result := Result + '\r';
      #0..#8, #11, #12, #14..#31:
        Result := Result + '\u' + IntToHex(Ord(mChar), 4);
    else
      Result := Result + mChar;
    end;
  end;
  Result := Result + '"';
end;

function Member(const AKey, AValue: string): string;
begin
  Result := Quoted(AKey) + ': ' + Quoted(AValue);
end;

/// <summary>Der Eintrag als Objekt; die erste Zeile ohne Einrückung, AIndent ist die der Zeile, in der er steht.
/// </summary>
function ComponentText(const AEntry: TSbomComponentSetting; const AIndent, ALineBreak: string): string;
var
  mMembers: TArray<string>;
  mIndex: Integer;
begin
  mMembers := TArray<string>.Create(Member('match', AEntry.Match), Member('name', AEntry.Name),
    Member('version', AEntry.Version), Member('license', AEntry.License));
  if AEntry.Supplier <> '' then
  begin
    mMembers := mMembers + [Member('supplier', AEntry.Supplier)];
  end;
  if AEntry.Purl <> '' then
  begin
    mMembers := mMembers + [Member('purl', AEntry.Purl)];
  end;
  Result := '{' + ALineBreak;
  for mIndex := 0 to High(mMembers) do
  begin
    Result := Result + AIndent + Indent(1) + mMembers[mIndex] + IfThen(mIndex < High(mMembers), ',', '') + ALineBreak;
  end;
  Result := Result + AIndent + '}';
end;

function ComponentsMember(const AEntry: TSbomComponentSetting; const ALineBreak: string): string;
begin
  Result := '"components": [' + ALineBreak + Indent(cEntryLevel) +
    ComponentText(AEntry, Indent(cEntryLevel), ALineBreak) + ALineBreak + Indent(cComponentsLevel) + ']';
end;

function SbomMember(const AEntry: TSbomComponentSetting; const ALineBreak: string): string;
begin
  Result := '"sbom": {' + ALineBreak + Indent(cComponentsLevel) + ComponentsMember(AEntry, ALineBreak) + ALineBreak +
    Indent(cSbomLevel) + '}';
end;

function KeyIndex(ANode: TJsonNode; const AKey: string): Integer;
begin
  for Result := 0 to ANode.Count - 1 do
  begin
    if ANode.Keys[Result] = AKey then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

/// <summary>Hängt ASnippet an ANode (Objekt oder Liste, ALevel tief) an; die Glieder stehen eine Stufe tiefer. Ein
/// Komma hinter dem letzten Glied bleibt, wo es steht.</summary>
procedure AppendTo(const AText: string; ANode: TJsonNode; ALevel: Integer; const ASnippet, ALineBreak: string;
  out AEdit: TSbomSettingsEdit);
begin
  AEdit := Default(TSbomSettingsEdit);
  if ANode.Count > 0 then
  begin
    AEdit.Offset := ANode[ANode.Count - 1].Stop;
    AEdit.NewText := ',' + ALineBreak + Indent(ALevel + 1) + ASnippet;
  end
  else if Trim(Copy(AText, ANode.Start + 2, ANode.Stop - ANode.Start - 2)) = '' then
  begin
    AEdit.Offset := ANode.Start + 1;
    AEdit.Removed := ANode.Stop - ANode.Start - 2;
    AEdit.NewText := ALineBreak + Indent(ALevel + 1) + ASnippet + ALineBreak + Indent(ALevel);
  end
  else
  begin
    AEdit.Offset := ANode.Start + 1;
    AEdit.NewText := ALineBreak + Indent(ALevel + 1) + ASnippet;
  end;
end;

/// <summary>Trägt AEntry in das Objekt "sbom" ein; False, wenn "components" keine Liste ist.</summary>
function AddToSbom(const AText: string; ASbom: TJsonNode; const AEntry: TSbomComponentSetting;
  const ALineBreak: string; out AEdit: TSbomSettingsEdit): Boolean;
var
  mIndex: Integer;
begin
  Result := True;
  mIndex := KeyIndex(ASbom, 'components');
  if mIndex < 0 then
  begin
    AppendTo(AText, ASbom, cSbomLevel, ComponentsMember(AEntry, ALineBreak), ALineBreak, AEdit);
  end
  else if ASbom[mIndex].Kind = TJsonKind.Array_ then
  begin
    AppendTo(AText, ASbom[mIndex], cComponentsLevel, ComponentText(AEntry, Indent(cEntryLevel), ALineBreak),
      ALineBreak, AEdit);
  end
  else
  begin
    Result := False;
  end;
end;

{ TSbomSettingsEdits }

class function TSbomSettingsEdits.AddComponent(const AText: string; const AEntry: TSbomComponentSetting;
  out AEdit: TSbomSettingsEdit): Boolean;
var
  mRoot: TJsonNode;
  mIndex: Integer;
  mLineBreak: string;
begin
  AEdit := Default(TSbomSettingsEdit);
  mRoot := nil;
  try
    mRoot := TJsonTree.Parse(AText);
  except
    on EJsonTreeError do
    begin
      FreeAndNil(mRoot);
    end;
  end;
  if mRoot = nil then
  begin
    Exit(False);
  end;
  try
    Result := mRoot.Kind = TJsonKind.Object_;
    if not Result then
    begin
      Exit;
    end;
    mLineBreak := TTextLines.LineBreakOf(AText);
    mIndex := KeyIndex(mRoot, 'sbom');
    if mIndex < 0 then
    begin
      AppendTo(AText, mRoot, 0, SbomMember(AEntry, mLineBreak), mLineBreak, AEdit);
    end
    else
    begin
      Result := (mRoot[mIndex].Kind = TJsonKind.Object_) and
        AddToSbom(AText, mRoot[mIndex], AEntry, mLineBreak, AEdit);
    end;
  finally
    mRoot.Free;
  end;
end;

class function TSbomSettingsEdits.Applied(const AText: string; const AEdit: TSbomSettingsEdit): string;
begin
  Result := Copy(AText, 1, AEdit.Offset) + AEdit.NewText + Copy(AText, AEdit.Offset + AEdit.Removed + 1, MaxInt);
end;

end.
