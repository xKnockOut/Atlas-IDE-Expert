/// <summary>Überwachte Ausdrücke je Klasse oder Unit im Fenster „Variablen“ ohne IDE: Bindung und Anordnung.</summary>
/// <remarks>
/// Überwachte Ausdrücke je Klasse oder Unit im Fenster „Variablen“ (#2550), ohne IDE:
///   - TAtlasWatchScope (Atlas.IDE.Debugger.Debug.Contract.Variables): Bindung eines Ausdrucks: überall, an eine
///     Klasse („class:TAuftragsLauf“) oder an eine Unit („unit:Auftrag.Lauf“); so steht sie im Feld scope der Ablage.
///     Unbekanntes gilt als überall.
///   - TAtlasWatchPlace (ebenda): wo das Programm hält: Unit, Klasse der Methode und ihre Vorfahren. Aus der Antwort
///     von atlas.server.debugVariables (unit, class, ancestors); ohne Server aus dem Rahmen der IDE
///     („Auftrag.Lauf.TAuftragsLauf.LeseBericht“ in Auftrag.Lauf.pas), dann ohne Vorfahren. Eine Bindung an eine
///     Klasse gilt auch in ihren Nachfahren, soweit die Vorfahren bekannt sind.
///   - TAtlasWatchArrange: was der Reiter Überwachung zeigt: erst die passenden gebundenen, dann die überall
///     geltenden, jeweils in der Reihenfolge des Hinzufügens; die übrigen sind ausgeblendet und stehen auf Wunsch
///     danach. Ohne bekannten Ort (kein Rahmen mit Quelltext) passt keine Bindung.
///   - TAtlasWatchScopes liest und schreibt Bindungen und Orte und prüft, ob eine Bindung an einem Ort gilt.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.WatchScopes;

interface

uses
  System.JSON,
  Atlas.IDE.Debugger.Debug.Contract.Variables;

type
  TAtlasWatchScopes = class
  public
    /// <summary>Bindung aus dem Feld scope der Ablage; leer oder unbekannt: überall.</summary>
    class function Parse(const AText: string): TAtlasWatchScope; static;
    /// <summary>Für das Feld scope; '' bei Everywhere.</summary>
    class function ToText(const AScope: TAtlasWatchScope): string; static;
    /// <summary>Ort aus der Antwort von atlas.server.debugVariables; leer, wenn sie keine Felder dazu hat.</summary>
    class function ReadPlace(AJson: TJSONObject): TAtlasWatchPlace; static;
    /// <summary>Ort aus der Routine eines Rahmens („Unit.TKlasse.Methode“) und seiner Datei.</summary>
    class function PlaceFromFrame(const ARoutine, AFileName: string): TAtlasWatchPlace; static;
    /// <summary>Gilt ein Ausdruck mit AScope an APlace?</summary>
    class function Matches(const APlace: TAtlasWatchPlace; const AScope: TAtlasWatchScope): Boolean; static;
  end;

  TAtlasWatchArrange = record
  public
    /// <summary>AWatches in der Reihenfolge des Hinzufügens. AEnabled aus: alle wie bisher in dieser Reihenfolge.
    /// AShowHidden: ausgeblendete hinten anhängen (sie zählen trotzdem in Hidden).</summary>
    class function Arrange(const AWatches: TAtlasScopedWatches; const APlace: TAtlasWatchPlace;
      AEnabled, AShowHidden: Boolean): TAtlasWatchArrangement; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Json;

const
  cClassPrefix = 'class:';
  cUnitPrefix = 'unit:';

/// <summary>Dateiname ohne Ordner und Endung; trennt an \ und / (der Debugger liefert Windows-Pfade).</summary>
function UnitOfFile(const AFileName: string): string;
var
  mStart, mDot: Integer;
begin
  mStart := LastDelimiter('\/', AFileName);
  Result := Copy(AFileName, mStart + 1, MaxInt);
  mDot := LastDelimiter('.', Result);
  if mDot > 0 then
  begin
    Result := Copy(Result, 1, mDot - 1);
  end;
end;

/// <summary>Teil vor dem letzten Punkt außerhalb spitzer Klammern, ohne Typparameter; '' ohne Punkt.</summary>
function OwnerOf(const ARoutine: string): string;
var
  mDepth, mIndex, mDot: Integer;
begin
  mDepth := 0;
  mDot := 0;
  for mIndex := 1 to Length(ARoutine) do
  begin
    case ARoutine[mIndex] of
      '<':
        Inc(mDepth);
      '>':
        Dec(mDepth);
      '.':
        if mDepth = 0 then
        begin
          mDot := mIndex;
        end;
    end;
  end;
  Result := '';
  // Generische Klassen und solche in Klammern: zu unsicher, der Ausdruck gilt dann nur für die Unit.
  if (mDot > 1) and (Pos('<', Copy(ARoutine, 1, mDot - 1)) = 0) then
  begin
    Result := Copy(ARoutine, 1, mDot - 1);
  end;
end;

{ TAtlasWatchScopes }

class function TAtlasWatchScopes.Parse(const AText: string): TAtlasWatchScope;
var
  mText: string;
begin
  mText := Trim(AText);
  if SameText(Copy(mText, 1, Length(cClassPrefix)), cClassPrefix) then
  begin
    Result := TAtlasWatchScope.ForClass(Copy(mText, Length(cClassPrefix) + 1, MaxInt));
  end
  else if SameText(Copy(mText, 1, Length(cUnitPrefix)), cUnitPrefix) then
  begin
    Result := TAtlasWatchScope.ForUnit(Copy(mText, Length(cUnitPrefix) + 1, MaxInt));
  end
  else
  begin
    Result := TAtlasWatchScope.Everywhere;
  end;
end;

class function TAtlasWatchScopes.ToText(const AScope: TAtlasWatchScope): string;
begin
  case AScope.Kind of
    TAtlasWatchScopeKind.ClassType:
      Result := cClassPrefix + AScope.Name;
    TAtlasWatchScopeKind.UnitName:
      Result := cUnitPrefix + AScope.Name;
  else
    Result := '';
  end;
end;

class function TAtlasWatchScopes.ReadPlace(AJson: TJSONObject): TAtlasWatchPlace;
begin
  Result := Default(TAtlasWatchPlace);
  if AJson = nil then
  begin
    Exit;
  end;
  Result.UnitName := TJsonRead.TrimmedText(AJson, 'unit');
  Result.TypeName := TJsonRead.TrimmedText(AJson, 'class');
  Result.Ancestors := TJsonRead.TrimmedStrings(AJson, 'ancestors');
end;

class function TAtlasWatchScopes.PlaceFromFrame(const ARoutine, AFileName: string): TAtlasWatchPlace;
var
  mRoutine: string;
begin
  Result := Default(TAtlasWatchPlace);
  Result.UnitName := UnitOfFile(AFileName);
  mRoutine := Trim(ARoutine);
  if Result.UnitName = '' then
  begin
    Exit;
  end;
  // „Auftrag.Lauf.TAuftragsLauf.LeseBericht“: erst die Unit ab, dann die Methode.
  if SameText(Copy(mRoutine, 1, Length(Result.UnitName) + 1), Result.UnitName + '.') then
  begin
    mRoutine := Copy(mRoutine, Length(Result.UnitName) + 2, MaxInt);
    Result.TypeName := OwnerOf(mRoutine);
  end;
end;

class function TAtlasWatchScopes.Matches(const APlace: TAtlasWatchPlace; const AScope: TAtlasWatchScope): Boolean;
var
  mAncestor: string;
begin
  case AScope.Kind of
    TAtlasWatchScopeKind.ClassType:
      begin
        Result := (APlace.TypeName <> '') and SameText(APlace.TypeName, AScope.Name);
        if Result or (APlace.TypeName = '') then
        begin
          Exit;
        end;
        for mAncestor in APlace.Ancestors do
        begin
          if SameText(mAncestor, AScope.Name) then
          begin
            Exit(True);
          end;
        end;
      end;
    TAtlasWatchScopeKind.UnitName:
      Result := APlace.Known and SameText(APlace.UnitName, AScope.Name);
  else
    Result := True;
  end;
end;

{ TAtlasWatchArrange }

class function TAtlasWatchArrange.Arrange(const AWatches: TAtlasScopedWatches; const APlace: TAtlasWatchPlace;
  AEnabled, AShowHidden: Boolean): TAtlasWatchArrangement;
var
  mBound, mGeneral, mHidden: TAtlasScopedWatches;
  mWatch: TAtlasScopedWatch;
begin
  Result := Default(TAtlasWatchArrangement);
  if not AEnabled then
  begin
    Result.Shown := Copy(AWatches);
    Exit;
  end;
  mBound := nil;
  mGeneral := nil;
  mHidden := nil;
  for mWatch in AWatches do
  begin
    if mWatch.Scope.Kind = TAtlasWatchScopeKind.Everywhere then
    begin
      mGeneral := mGeneral + [mWatch];
    end
    else if TAtlasWatchScopes.Matches(APlace, mWatch.Scope) then
    begin
      mBound := mBound + [mWatch];
    end
    else
    begin
      mHidden := mHidden + [mWatch];
    end;
  end;
  Result.Shown := mBound + mGeneral;
  Result.Hidden := Length(mHidden);
  if AShowHidden then
  begin
    Result.Shown := Result.Shown + mHidden;
  end;
end;

end.
