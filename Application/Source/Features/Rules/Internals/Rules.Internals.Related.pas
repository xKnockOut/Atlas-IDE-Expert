/// <summary>Weitere Stellen eines Befunds: meldet sie über IRuleRelatedReport, sofern der Bericht das kann.</summary>
/// <remarks>
/// Weitere Stellen eines Befunds (#2569): Eine Regel mit zweitem Ort (freigegeben in, erste Deklaration, Methode
/// im Vorfahr) meldet ihn über diesen Helfer, statt selbst nach IRuleRelatedReport zu fragen. Ein Bericht ohne die
/// Erweiterung (Test-Double) meldet den Treffer ohne die weiteren Stellen. Datenflussregeln geben dazu den Weg zum
/// Befund mit (#2574, Path).
/// </remarks>
unit Rules.Internals.Related;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Findings.Contract,
  Rules.Contract,
  Atlas.Common.Severity.Contract;

type
  /// <summary>Meldet Treffer mit weiteren Stellen.</summary>
  TRuleRelatedPlaces = class
  public
    const
      /// <summary>Obergrenze der weiteren Stellen je Befund; mehr zeigen nur das Rauschen.</summary>
      cMaxPlaces = 5;
      /// <summary>Obergrenze der Schritte eines Wegs; ein längerer behält Anfang und Ende.</summary>
      cMaxSteps = 24;
    /// <summary>Weitere Stelle AFileName (leer: die geprüfte Datei) mit der Beschriftung AMessage.</summary>
    class function Place(const AFileName: string; const ARange: TTextRange; const AMessage: string): TRuleRelated;
      static;
    /// <summary>Meldet den Treffer wie IRuleReport.Add und hängt höchstens cMaxPlaces weitere Stellen an.</summary>
    class procedure Add(const AReport: IRuleReport; const ARange: TTextRange; const AMessage: string;
      AConfidence: TRuleConfidence; const AFixes: TArray<TRuleFix>; const ARelated: TArray<TRuleRelated>);
      overload; static;
    /// <summary>Wie oben, dazu der Weg zum Befund (#2574); höchstens cMaxSteps Schritte.</summary>
    class procedure Add(const AReport: IRuleReport; const ARange: TTextRange; const AMessage: string;
      AConfidence: TRuleConfidence; const AFixes: TArray<TRuleFix>; const ARelated: TArray<TRuleRelated>;
      const APath: TArray<TRuleStep>); overload; static;
    /// <summary>Schritt mit Ort, Art und Beschriftung; AFileName leer = die geprüfte Datei.</summary>
    class function Step(const AFileName: string; const ARange: TTextRange; AKind: TRuleStepKind;
      const AMessage: string): TRuleStep; static;
    /// <summary>APath auf höchstens cMaxSteps Schritte gekürzt: der Anfang, dann das Ende.</summary>
    class function Shortened(const APath: TArray<TRuleStep>): TArray<TRuleStep>; static;
  end;

implementation

uses
  System.SysUtils;

{ TRuleRelatedPlaces }

class function TRuleRelatedPlaces.Place(const AFileName: string; const ARange: TTextRange;
  const AMessage: string): TRuleRelated;
begin
  Result := Default(TRuleRelated);
  Result.FileName := AFileName;
  Result.Range := ARange;
  Result.Message := AMessage;
end;

class function TRuleRelatedPlaces.Step(const AFileName: string; const ARange: TTextRange; AKind: TRuleStepKind;
  const AMessage: string): TRuleStep;
begin
  Result := Default(TRuleStep);
  Result.FileName := AFileName;
  Result.Range := ARange;
  Result.Kind := AKind;
  Result.Message := AMessage;
end;

class function TRuleRelatedPlaces.Shortened(const APath: TArray<TRuleStep>): TArray<TRuleStep>;
const
  cHead = 4;
begin
  if Length(APath) <= cMaxSteps then
  begin
    Exit(APath);
  end;
  // Bei einem langen Weg zählen der Anfang (Freigabe, erste Bedingungen) und das Ende (Zugriff).
  Result := Copy(APath, 0, cHead);
  Result := Result + Copy(APath, Length(APath) - (cMaxSteps - cHead), cMaxSteps - cHead);
end;

class procedure TRuleRelatedPlaces.Add(const AReport: IRuleReport; const ARange: TTextRange; const AMessage: string;
  AConfidence: TRuleConfidence; const AFixes: TArray<TRuleFix>; const ARelated: TArray<TRuleRelated>);
begin
  Add(AReport, ARange, AMessage, AConfidence, AFixes, ARelated, nil);
end;

class procedure TRuleRelatedPlaces.Add(const AReport: IRuleReport; const ARange: TTextRange; const AMessage: string;
  AConfidence: TRuleConfidence; const AFixes: TArray<TRuleFix>; const ARelated: TArray<TRuleRelated>;
  const APath: TArray<TRuleStep>);
var
  mExtended: IRuleRelatedReport;
  mPlaces: TArray<TRuleRelated>;
begin
  mPlaces := ARelated;
  if Length(mPlaces) > cMaxPlaces then
  begin
    mPlaces := Copy(mPlaces, 0, cMaxPlaces);
  end;
  if ((mPlaces <> nil) or (APath <> nil)) and Supports(AReport, IRuleRelatedReport, mExtended) then
  begin
    mExtended.AddWithPath(ARange, AMessage, AConfidence, AFixes, mPlaces, Shortened(APath));
  end
  else
  begin
    AReport.Add(ARange, AMessage, AConfidence, AFixes);
  end;
end;

end.
