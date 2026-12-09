unit Rules.Related;

// Weitere Stellen eines Befunds (#2569): Eine Regel mit zweitem Ort (freigegeben in, erste Deklaration, Methode
// im Vorfahr) meldet ihn über diesen Helfer, statt selbst nach IRuleRelatedReport zu fragen. Ein Bericht ohne die
// Erweiterung (Test-Double) meldet den Treffer ohne die weiteren Stellen.

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Findings.Contract,
  Rules.Contract;

type
  /// <summary>Meldet Treffer mit weiteren Stellen.</summary>
  TRuleRelatedPlaces = class
  public
    const
      /// <summary>Obergrenze der weiteren Stellen je Befund; mehr zeigen nur das Rauschen.</summary>
      cMaxPlaces = 5;
    /// <summary>Weitere Stelle AFileName (leer: die geprüfte Datei) mit der Beschriftung AMessage.</summary>
    class function Place(const AFileName: string; const ARange: TTextRange; const AMessage: string): TRuleRelated;
      static;
    /// <summary>Meldet den Treffer wie IRuleReport.Add und hängt höchstens cMaxPlaces weitere Stellen an.</summary>
    class procedure Add(const AReport: IRuleReport; const ARange: TTextRange; const AMessage: string;
      AConfidence: TRuleConfidence; const AFixes: TArray<TRuleFix>; const ARelated: TArray<TRuleRelated>); static;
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

class procedure TRuleRelatedPlaces.Add(const AReport: IRuleReport; const ARange: TTextRange; const AMessage: string;
  AConfidence: TRuleConfidence; const AFixes: TArray<TRuleFix>; const ARelated: TArray<TRuleRelated>);
var
  mExtended: IRuleRelatedReport;
  mPlaces: TArray<TRuleRelated>;
begin
  mPlaces := ARelated;
  if Length(mPlaces) > cMaxPlaces then
  begin
    mPlaces := Copy(mPlaces, 0, cMaxPlaces);
  end;
  if (mPlaces <> nil) and Supports(AReport, IRuleRelatedReport, mExtended) then
  begin
    mExtended.AddWithRelated(ARange, AMessage, AConfidence, AFixes, mPlaces);
  end
  else
  begin
    AReport.Add(ARange, AMessage, AConfidence, AFixes);
  end;
end;

end.
