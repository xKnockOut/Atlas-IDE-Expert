/// <summary>Neue Signatur einer Routine: ihre Parameter und der Aufruf, mit dem die alte Überladung weiterreicht.</summary>
/// <remarks>Gemeinsames von „Signatur ändern“ (#100) und der Prüfregel zu Standardwerten. Köpfe, Parameterlisten und
/// Verwendungen eines Namens liest Atlas.Common.Pascal.Signatures; neue Listen und umgestellte Aufrufe bildet
/// Editing.Internals.ChangeSignature.Edits.</remarks>
unit Atlas.Common.Pascal.SignatureChanges;

interface

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Signatures;

type
  /// <summary>Ein Parameter der neuen Signatur.</summary>
  TParameterChange = record
    /// <summary>Stelle in der alten Liste; -1 = neuer Parameter.</summary>
    Origin: Integer;
    Name: string;
    /// <summary>Nur bei neuen Parametern; vorhandene behalten Typ und Modifizierer.</summary>
    TypeName: string;
    Modifier: string;
    /// <summary>Neue Parameter: Wert, den bisherige Aufrufer übergeben.</summary>
    Value: string;
    /// <summary>Behaltener Parameter: ursprüngliche Stelle AOrigin (ab 0), neuer Name AName.</summary>
    class function Kept(AOrigin: Integer; const AName: string): TParameterChange; static;
    /// <summary>Neuer Parameter (Origin -1) mit Name, Typ, Modifizierer ('' ohne) und Wert für die Aufrufe.</summary>
    class function Added(const AName, ATypeName, AModifier, AValue: string): TParameterChange; static;
  end;

  /// <summary>Weiterreichen der alten an die neue Signatur.</summary>
  TChangeSignature = class
  public
    /// <summary>Aufruf der neuen Signatur aus der alten Überladung: alte Parameter nach Namen, neue mit Value.
    /// Mit "Result := " bei Funktionen.</summary>
    class function ForwardCall(const AHeader: TSignatureHeader; const AOld: TArray<TSignatureParameter>;
      const AChanges: TArray<TParameterChange>): string; static;
  end;

implementation

{ TParameterChange }

class function TParameterChange.Kept(AOrigin: Integer; const AName: string): TParameterChange;
begin
  Result := Default(TParameterChange);
  Result.Origin := AOrigin;
  Result.Name := AName;
end;

class function TParameterChange.Added(const AName, ATypeName, AModifier, AValue: string): TParameterChange;
begin
  Result := Default(TParameterChange);
  Result.Origin := -1;
  Result.Name := AName;
  Result.TypeName := ATypeName;
  Result.Modifier := AModifier;
  Result.Value := AValue;
end;

{ TChangeSignature }

class function TChangeSignature.ForwardCall(const AHeader: TSignatureHeader; const AOld: TArray<TSignatureParameter>;
  const AChanges: TArray<TParameterChange>): string;
var
  mArguments: TArray<string>;
  mChange: TParameterChange;
  mName: string;
begin
  mArguments := nil;
  for mChange in AChanges do
  begin
    if (mChange.Origin >= 0) and (mChange.Origin <= High(AOld)) then
    begin
      mArguments := mArguments + [AOld[mChange.Origin].Name];
    end
    else
    begin
      mArguments := mArguments + [mChange.Value];
    end;
  end;
  mName := AHeader.QualifiedName;
  if LastDelimiter('.', mName) > 0 then
  begin
    mName := Copy(mName, LastDelimiter('.', mName) + 1, MaxInt);
  end;
  Result := mName;
  if Length(mArguments) > 0 then
  begin
    Result := Result + '(' + string.Join(', ', mArguments) + ')';
  end;
  if AHeader.IsFunction then
  begin
    Result := 'Result := ' + Result;
  end;
  Result := Result + ';';
end;

end.
