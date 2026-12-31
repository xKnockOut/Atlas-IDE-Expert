/// <summary>Vertrag der angemeldeten Bereiche der Willkommensseite.</summary>
/// <remarks>
/// Bereiche der Seite (#753): Was die Shell vom Feature braucht, ohne dessen Logik selbst einzubinden. Umgesetzt
/// in Atlas.IDE.Welcome.Page.Providers.*; die Shell erzeugt die Umsetzung.</remarks>
unit Atlas.IDE.Welcome.Page.Contract.Sections;

interface

uses
  System.SysUtils,
  Atlas.IDE.Welcome.Page.Contract;

type
  /// <summary>Angemeldete Bereiche der Seite und ihre Beobachter.</summary>
  IAtlasWelcomeSections = interface
    ['{AE53349D-4C70-5278-B5E7-A834267CD445}']
    /// <summary>Meldet ASection an; ein Bereich mit derselben Kennung wird ersetzt.</summary>
    procedure Add(const ASection: TAtlasWelcomeSection);
    /// <summary>Meldet den Bereich AId ab und benachrichtigt die Beobachter.</summary>
    procedure Remove(const AId: string);
    /// <summary>Angemeldeter Bereich AId; False, wenn es ihn nicht gibt.</summary>
    function Find(const AId: string; out ASection: TAtlasWelcomeSection): Boolean;
    /// <summary>Alle angemeldeten Bereiche nach Order, dann Kennung.</summary>
    function All: TArray<TAtlasWelcomeSection>;
    /// <summary>Nur die Bereiche, deren Schalter an ist, in derselben Reihenfolge.</summary>
    function Visible: TArray<TAtlasWelcomeSection>;
    /// <summary>Kennungen von Visible.</summary>
    function VisibleIds: TArray<string>;
    /// <summary>Inhalt des Bereichs AId hat sich geändert (Beobachter erhalten AId).</summary>
    procedure Changed(const AId: string); overload;
    /// <summary>Auswahl oder Schalter geändert (Beobachter erhalten '').</summary>
    procedure Changed; overload;
    /// <summary>Zählt jede Meldung.</summary>
    function Version: Integer;
    /// <summary>Beobachter; AId = geänderter Bereich oder '' für alle.</summary>
    function AddListener(const AListener: TProc<string>): Integer;
    /// <summary>Meldet den Beobachter AHandle ab.</summary>
    procedure RemoveListener(AHandle: Integer);
  end;

implementation

end.
