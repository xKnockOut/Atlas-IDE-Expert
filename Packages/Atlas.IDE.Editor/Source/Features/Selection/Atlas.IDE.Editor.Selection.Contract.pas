/// <summary>Vertrag des Features Auswahl: Rechnung für das Hosting und Befehle für Menü, Tasten und
/// Befehlspalette.</summary>
/// <remarks>
/// Auswahl erweitern und verkleinern (#399) und F3 mit Markierung: die Rechnung als Interface (IAtlasSelectionRules)
/// und die Befehle als Methodenreferenzen (TAtlasSelectionActions). Die Rechnung steht in
/// Atlas.IDE.Editor.Selection.Internals.Steps und .Search; die Composition des Features reicht sie dem Hosting.
/// </remarks>
unit Atlas.IDE.Editor.Selection.Contract;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract;

type
  /// <summary>Rechnung der Auswahl für das Hosting.</summary>
  IAtlasSelectionRules = interface
    ['{5B7D0C2E-64A1-4E0B-9C53-1F7A86D2E0B4}']
    /// <summary>Nächstgrößerer Bereich der Kette um ACurrent; False, wenn keiner mehr kommt.</summary>
    function Expand(const AChain: TArray<TLspRange>; const ACurrent: TLspRange; out ANext: TLspRange): Boolean;
    /// <summary>Nächstkleinerer Bereich in ACurrent; False bei leerer Auswahl.</summary>
    function Shrink(const AChain: TArray<TLspRange>; const ACurrent: TLspRange; out ANext: TLspRange): Boolean;
    /// <summary>Wo die Kette geholt wird: am Anker, solange ACurrent ihn enthält, sonst am Anfang der
    /// Auswahl.</summary>
    function ChainPosition(const ACurrent: TLspRange; AHasAnchor: Boolean;
      const AAnchor: TLspTextPosition): TLspTextPosition;
    /// <summary>Nächstes (ABackward: vorheriges) Vorkommen von ANeedle ab AFrom, ohne Groß-/Kleinschreibung und
    /// über das Dateiende hinweg; False ohne Treffer.</summary>
    function Find(const ALines: TArray<string>; const ANeedle: string; const AFrom: TLspTextPosition;
      ABackward: Boolean; out AFound: TLspRange): Boolean;
  end;

  /// <summary>Befehle des Features; leer (Default), solange es nicht läuft.</summary>
  TAtlasSelectionActions = record
    /// <summary>Auswahl um einen Schritt erweitern.</summary>
    Expand: TProc;
    /// <summary>Auswahl um einen Schritt verkleinern.</summary>
    Shrink: TProc;
    /// <summary>F3 bzw. (True) Umschalt+F3 mit einzeiliger Markierung; False, wenn die Taste an die IDE geht.
    /// </summary>
    TryFind: TFunc<Boolean, Boolean>;
    /// <summary>TryFind, wenn gesetzt; sonst False.</summary>
    function RunTryFind(ABackward: Boolean): Boolean;
  end;

implementation

{ TAtlasSelectionActions }

function TAtlasSelectionActions.RunTryFind(ABackward: Boolean): Boolean;
begin
  Result := Assigned(TryFind) and TryFind(ABackward);
end;

end.
