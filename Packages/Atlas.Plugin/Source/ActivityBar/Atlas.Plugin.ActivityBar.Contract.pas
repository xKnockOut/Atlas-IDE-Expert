/// <summary>Vertrag der Aktivitätsleisten: Seite einer Leiste, Klickverhalten und Kontext der Belegung.</summary>
/// <remarks>
/// Contract des Plugin-Features ActivityBar (#3055): Seite einer Aktivitätsleiste, Klickverhalten und Kontext der
/// Belegung. Der Vertrag zwischen Modulen (Atlas.IDE.Base.Foundation.ActivityBar) nennt damit Vorgabe-Seite und
/// Vorgabe-Kontexte eines Eintrags; Belegung und Klickentscheidung (Atlas.Plugin.ActivityBar.Layout) rechnen damit.
/// </remarks>
unit Atlas.Plugin.ActivityBar.Contract;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Leiste links bzw. rechts am IDE-Hauptfenster.</summary>
  TAtlasActivitySide = (Left, Right);
  /// <summary>Klickverhalten (ui.activityBar.mode): Toggle blendet nur das eine Fenster ein und aus, Switch blendet
  /// beim Zeigen die anderen gezeigten Fenster derselben Leiste aus.</summary>
  TAtlasActivityMode = (Toggle, Switch);
  /// <summary>Kontext mit eigener Belegung der Leisten: Formular-Designer vorn, Code-Editor vorn, Debug-Sitzung
  /// läuft (hat Vorrang).</summary>
  TAtlasActivityContext = (Designer, Editor, Debugger);
{$SCOPEDENUMS OFF}
  TAtlasActivityContexts = set of TAtlasActivityContext;

implementation

end.
