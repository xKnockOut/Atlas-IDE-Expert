unit Atlas.Tests.BlameSamples;

// Mustereinträge der Zeilenhistorie (blame) für Tests der Änderungsmarken.

interface

uses
  Atlas.VersionControl.Repository.Contract;

type
  /// <summary>Mustereinträge der Zeilenhistorie.</summary>
  TBlameSamples = record
  public
    /// <summary>Eintrag zu Zeile 1 in Revision abc1234.</summary>
    class function Entry(const AAuthor, ASummary: string; ADate: TDateTime): TAtlasVcsBlameLine; static;
  end;

implementation

{ TBlameSamples }

class function TBlameSamples.Entry(const AAuthor, ASummary: string; ADate: TDateTime): TAtlasVcsBlameLine;
begin
  Result := Default(TAtlasVcsBlameLine);
  Result.Line := 1;
  Result.Revision := 'abc1234';
  Result.Author := AAuthor;
  Result.Summary := ASummary;
  Result.Date := ADate;
end;

end.
