from django.test import TestCase
from django.urls import reverse

from logistic.models import Product, Stock, StockProduct


class DemoPagesTest(TestCase):
    fixtures = ["demo_data.json"]

    def test_home_page(self):
        response = self.client.get(reverse("home"))
        self.assertEqual(response.status_code, 200)
        self.assertContains(response, "Склады и товары")
        self.assertContains(response, "Кофе в зёрнах 1 кг")

    def test_products_page(self):
        response = self.client.get(reverse("product_list"))
        self.assertEqual(response.status_code, 200)
        self.assertContains(response, "Кофе в зёрнах 1 кг")
        self.assertContains(response, "Шоколад тёмный 90 г")

    def test_stocks_page(self):
        response = self.client.get(reverse("stock_list"))
        self.assertEqual(response.status_code, 200)
        self.assertContains(response, "Склад №1")
        self.assertContains(response, "Кофе в зёрнах 1 кг")

    def test_fixture_data(self):
        self.assertEqual(Product.objects.count(), 5)
        self.assertEqual(Stock.objects.count(), 3)
        self.assertEqual(StockProduct.objects.count(), 9)

    def test_coffee_description_is_russian(self):
        coffee = Product.objects.get(pk=1)
        self.assertIn("фильтр-кофе", coffee.description)
        self.assertNotIn("滤网", coffee.description)
