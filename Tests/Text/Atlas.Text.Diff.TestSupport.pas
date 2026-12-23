unit Atlas.Text.Diff.TestSupport;

// Gemeinsames der Tests beider Zeilenvergleiche (Atlas.Text.Diff und Atlas.Text.Diff.Linear).

interface

uses
  Atlas.Text.Diff;

type
  TTextDiffTestSupport = record
  public
    /// <summary>Zahl der alten und neuen Zeilen in AHunks.</summary>
    class function ChangedLines(const AHunks: TArray<TTextLineHunk>): Integer; static;
  end;

implementation

class function TTextDiffTestSupport.ChangedLines(const AHunks: TArray<TTextLineHunk>): Integer;
var
  mHunk: TTextLineHunk;
begin
  Result := 0;
  for mHunk in AHunks do
  begin
    Inc(Result, mHunk.OldCount + mHunk.NewCount);
  end;
end;

end.
