/// <summary>Vertrag des Bau-Zwillings: was die Anzeige von außen braucht.</summary>
unit Atlas.IDE.Build.Twin.Contract.Display;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Twin.Contract;

type
  /// <summary>Setzt das Statusfeld auf AText mit dem Hinweis AHint; AText '' nimmt es weg.</summary>
  TAtlasTwinShowField = reference to procedure(const AText, AHint: string);

  /// <summary>Zeigt den Stand AState zur Zeit ANow im Fenster, sofern es offen ist.</summary>
  TAtlasTwinShowState = reference to procedure(const AState: TAtlasTwinRunState; ANow: TDateTime);

  /// <summary>Was die Anzeige von außen braucht.</summary>
  TAtlasTwinDisplayServices = record
    /// <summary>Gruppe oder Projekt, das ein Lauf jetzt bauen würde; '' ohne.</summary>
    Project: TFunc<string>;
    /// <summary>Statusfeld.</summary>
    ShowField: TAtlasTwinShowField;
    /// <summary>Fenster.</summary>
    ShowState: TAtlasTwinShowState;
    /// <summary>Uhr für Alter und Dauern; nil = Now.</summary>
    Clock: TFunc<TDateTime>;
  end;

implementation

end.
