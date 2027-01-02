/// <summary>Typen des Zeilenvergleichs, gemeinsam für beide Verfahren (Atlas.Text.Diff, Atlas.Text.Diff.Linear).
/// </summary>
unit Atlas.Text.Diff.Contract;

interface

type
  /// <summary>Geänderter Zeilenblock: im alten Text ab OldStart OldCount Zeilen, im neuen ab NewStart
  /// NewCount Zeilen (0-basiert).</summary>
  TTextLineHunk = record
    OldStart: Integer;
    OldCount: Integer;
    NewStart: Integer;
    NewCount: Integer;
  end;

implementation

end.
