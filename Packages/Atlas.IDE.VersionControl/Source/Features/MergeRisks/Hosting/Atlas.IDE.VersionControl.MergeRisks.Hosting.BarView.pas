/// <summary>Zustand der Leiste „Merge-Risiken“ und ihr Interface im Hosting (#3637).</summary>
unit Atlas.IDE.VersionControl.MergeRisks.Hosting.BarView;

interface

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.MergeRisks.Contract;

type
  /// <summary>Zustand der Leiste.</summary>
  TAtlasMergeRiskBarView = record
    /// <summary>Voller Text.</summary>
    Text: string;
    /// <summary>Kurze Fassung, wenn Text nicht neben die Knöpfe passt.</summary>
    ShortText: string;
    /// <summary>„Anzeigen“: Es gibt Stellen oder Textkonflikte.</summary>
    CanShow: Boolean;
    /// <summary>„Trotzdem zusammenführen“: Branch ausgecheckt und ohne Textkonflikte.</summary>
    CanMerge: Boolean;
  end;

  /// <summary>Leiste über dem Code-Editor; nur im Hauptthread.</summary>
  IAtlasMergeRisksBar = interface
    ['{0C7E4D15-6B2A-4F98-A3D1-7E95C8B0142F}']
    /// <summary>Zeigt AView bzw. frischt die Leiste auf; AOnButton nimmt die Klicks.</summary>
    procedure Show(const AView: TAtlasMergeRiskBarView; const AOnButton: TProc<TAtlasMergeRiskButton>);
    /// <summary>Entfernt die Leiste und vergisst den Rückruf.</summary>
    procedure Hide;
    /// <summary>Ordnet eine gezeigte Leiste neu ein, auch in neue Editorfenster, und nimmt die Farben der IDE neu;
    /// nach einem anderen Reiter oder Thema. Ohne gezeigte Leiste nichts.</summary>
    procedure Refresh;
  end;

implementation

end.
