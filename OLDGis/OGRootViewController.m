#import "OGRootViewController.h"
#import "OGConfig.h"
#import <MapKit/MapKit.h>
#import <CoreLocation/CoreLocation.h>

@interface OGRootViewController () <MKMapViewDelegate, UISearchBarDelegate, CLLocationManagerDelegate>
@property (nonatomic, strong) MKMapView *mapView;
@property (nonatomic, strong) CLLocationManager *locationManager;
@property (nonatomic, strong) UISearchBar *searchBar;
@end

@implementation OGRootViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];

    self.mapView = [[MKMapView alloc] initWithFrame:self.view.bounds];
    self.mapView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.mapView.delegate = self;
    self.mapView.showsUserLocation = YES;
    [self.view addSubview:self.mapView];

    self.locationManager = [[CLLocationManager alloc] init];
    self.locationManager.delegate = self;
    [self.locationManager requestWhenInUseAuthorization];
    [self.locationManager startUpdatingLocation];

    self.searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(12, 32, self.view.bounds.size.width - 24, 44)];
    self.searchBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.searchBar.placeholder = @"OLDGis: поиск мест";
    self.searchBar.delegate = self;
    [self.view addSubview:self.searchBar];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
    [searchBar resignFirstResponder];
    if (searchBar.text.length == 0) return;

    MKLocalSearchRequest *request = [[MKLocalSearchRequest alloc] init];
    request.naturalLanguageQuery = searchBar.text;
    request.region = self.mapView.region;

    MKLocalSearch *search = [[MKLocalSearch alloc] initWithRequest:request];
    [search startWithCompletionHandler:^(MKLocalSearchResponse *response, NSError *error) {
        [self.mapView removeAnnotations:self.mapView.annotations];
        for (MKMapItem *item in response.mapItems) {
            MKPointAnnotation *pin = [[MKPointAnnotation alloc] init];
            pin.coordinate = item.placemark.coordinate;
            pin.title = item.name;
            pin.subtitle = item.placemark.title;
            [self.mapView addAnnotation:pin];
        }
    }];
}

@end
